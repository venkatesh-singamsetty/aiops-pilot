#!/usr/bin/env bash
set -euo pipefail

# Post-Terraform AWS EKS Bootstrap Script (run ONLY after scripts/deploy-aws.sh succeeds)
# Installs StorageClass, AWS Load Balancer Controller, Argo CD, Jenkins, Observability,
# 1 Shared HTTPS ALB Ingress for all 4 URLs, and Route 53 ALIAS A records.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# Load shared defaults + single local .env override (gitignored)
# shellcheck disable=SC1091
[ -f "$ROOT_DIR/aiopspilot.env" ] && source "$ROOT_DIR/aiopspilot.env"
# shellcheck disable=SC1091
[ -f "$ROOT_DIR/aiopspilot.env.local" ] && source "$ROOT_DIR/aiopspilot.env.local"
if [ -f "$ROOT_DIR/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT_DIR/.env"
  set +a
fi

ENV_NAME="${ENV_NAME:-dev}"
HOST_SUFFIX=""
[ "$ENV_NAME" != "prod" ] && HOST_SUFFIX="-${ENV_NAME}"
TF_DIR="$ROOT_DIR/terraform/stack"
AWS_REGION="${AWS_REGION:-us-east-1}"
DOMAIN_NAME="${DOMAIN_NAME:-example.com}"
ADMIN_EMAIL="${ADMIN_EMAIL:-devops@${DOMAIN_NAME}}"
GITHUB_OWNER="${GITHUB_OWNER:-venkatesh-singamsetty}"
GITHUB_TOPIC="${GITHUB_TOPIC:-aiopspilot}"
ENABLE_LOGS_TRACES="${ENABLE_LOGS_TRACES:-true}"

CLUSTER_NAME="$(cd "$TF_DIR" && terraform output -raw eks_cluster_name)"
VPC_ID="$(cd "$TF_DIR" && terraform output -raw vpc_id)"
ZONE_ID="$(cd "$TF_DIR" && terraform output -raw route53_zone_id)"
ACM_CERT_ARN="$(cd "$TF_DIR" && terraform output -raw wildcard_acm_certificate_arn)"

echo "=== Bootstrapping EKS Cluster: $CLUSTER_NAME ($AWS_REGION) ==="
aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER_NAME"

kubectl apply -f "$ROOT_DIR/kubernetes/storage/aws-gp3-storageclass.yaml"
kubectl apply -f "$ROOT_DIR/kubernetes/namespaces/namespaces.yaml"
kubectl apply -f "$ROOT_DIR/kubernetes/rbac/jenkins-rbac.yaml"
kubectl apply -f "$ROOT_DIR/kubernetes/security/network-policies.yaml"

# Create Jenkins admin + GitHub token secrets outside Git if missing
if ! kubectl -n jenkins-system get secret jenkins-admin-credentials >/dev/null 2>&1; then
  ADMIN_PASS="$(openssl rand -base64 16 | tr -dc 'A-Za-z0-9' | head -c 16)"
  kubectl -n jenkins-system create secret generic jenkins-admin-credentials \
    --from-literal=jenkins-admin-user=admin \
    --from-literal=jenkins-admin-password="$ADMIN_PASS"
fi

if ! kubectl -n jenkins-system get secret jenkins-github-credentials >/dev/null 2>&1; then
  GH_TOK="${GITHUB_TOKEN:-${GH_PAT:-$(gh auth token 2>/dev/null || true)}}"
  if [ -n "$GH_TOK" ]; then
    kubectl -n jenkins-system create secret generic jenkins-github-credentials --from-literal=token="$GH_TOK"
  fi
fi

if [ -n "${OPENAI_API_KEY:-}" ]; then
  kubectl -n jenkins-system create secret generic portal-openai-secret \
    --from-literal=OPENAI_API_KEY="$OPENAI_API_KEY" \
    --dry-run=client -o yaml | kubectl apply -f -
fi

# Slack webhook for Alertmanager (secret stays outside Git; created before the Prometheus stack mounts it)
SLACK_HOOK="${SLACK_WEBHOOK_URL:-https://example.invalid/slack-disabled}"
kubectl -n observability create secret generic alertmanager-slack-secret \
  --from-literal=webhook_url="$SLACK_HOOK" \
  --dry-run=client -o yaml | kubectl apply -f -

# Install AWS Load Balancer Controller
helm repo add eks https://aws.github.io/eks-charts >/dev/null 2>&1 || true
helm repo add argo https://argoproj.github.io/argo-helm >/dev/null 2>&1 || true
helm repo add jenkins https://charts.jenkins.io >/dev/null 2>&1 || true
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts >/dev/null 2>&1 || true
helm repo update >/dev/null

helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --set clusterName="$CLUSTER_NAME" \
  --set region="$AWS_REGION" \
  --set vpcId="$VPC_ID" \
  --wait --timeout 5m

# Install Argo CD, Jenkins, and Prometheus/Grafana
helm upgrade --install argocd argo/argo-cd --namespace argocd --version 10.20.12 \
  --set configs.params."server\.insecure"=true --wait --timeout 5m

TMP_JENKINS_VALUES="$(mktemp)"
trap 'rm -f "$TMP_JENKINS_VALUES"' EXIT
sed -e "/name: JENKINS_EXTERNAL_URL/{n;s|value: \"[^\"]*\"|value: \"https://jenkins${HOST_SUFFIX}.${DOMAIN_NAME}/\"|;}" \
    -e "/name: ADMIN_EMAIL/{n;s|value: \"[^\"]*\"|value: \"${ADMIN_EMAIL}\"|;}" \
    -e "/name: GITHUB_OWNER/{n;s|value: \"[^\"]*\"|value: \"${GITHUB_OWNER}\"|;}" \
    -e "/name: GITHUB_TOPIC/{n;s|value: \"[^\"]*\"|value: \"${GITHUB_TOPIC}\"|;}" \
    "$ROOT_DIR/kubernetes/jenkins/controllers/controller-main/values-${ENV_NAME}.yaml" > "$TMP_JENKINS_VALUES"

helm upgrade --install jenkins-controller jenkins/jenkins \
  --namespace jenkins-system --version 5.15.20 \
  -f "$ROOT_DIR/kubernetes/jenkins/base/values.yaml" \
  -f "$TMP_JENKINS_VALUES" \
  --set-file controller.JCasC.configScripts.aiopspilot="$ROOT_DIR/kubernetes/jenkins/base/casc/jenkins.yaml" \
  --wait --timeout 8m

helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace observability --version 96.9.1 \
  -f "$ROOT_DIR/kubernetes/observability/prometheus/values-local.yaml" \
  -f "$ROOT_DIR/kubernetes/observability/prometheus/values-${ENV_NAME}.yaml" \
  --wait --timeout 5m
kubectl apply -f "$ROOT_DIR/kubernetes/observability/grafana/jenkins-dashboard-cm.yaml"
kubectl apply -f "$ROOT_DIR/kubernetes/observability/prometheus/alerts.yaml"

if [ "$ENABLE_LOGS_TRACES" = "true" ]; then
  echo "Installing Profile 3 MELT stack (Loki + Tempo + Grafana Alloy)..."
  helm repo add grafana https://grafana.github.io/helm-charts >/dev/null 2>&1 || true
  helm repo update grafana >/dev/null
  helm upgrade --install loki grafana/loki --namespace observability --version 6.24.0 \
    -f "$ROOT_DIR/kubernetes/observability/loki/values-local.yaml" \
    --set singleBinary.persistence.storageClass=gp3-encrypted --wait --timeout 5m
  helm upgrade --install tempo grafana/tempo --namespace observability --version 1.16.0 \
    -f "$ROOT_DIR/kubernetes/observability/tempo/values-local.yaml" \
    --set persistence.storageClassName=gp3-encrypted --wait --timeout 5m
  helm upgrade --install alloy grafana/alloy --namespace observability --version 0.11.0 \
    -f "$ROOT_DIR/kubernetes/observability/alloy/values-local.yaml" --wait --timeout 5m
fi

# Deploy AI Ops Portal (5th URL) with read-only RBAC, multi-arch GHCR image, and AWS settings
PORTAL_IMAGE="${PORTAL_IMAGE:-ghcr.io/${GITHUB_OWNER:-venkatesh-singamsetty}/aiops-pilot-portal:latest}"
kubectl apply -f "$ROOT_DIR/kubernetes/portal/rbac.yaml"
sed -e "s|image: aiops-pilot-portal:local|image: ${PORTAL_IMAGE}|g" \
    -e "s|imagePullPolicy: IfNotPresent|imagePullPolicy: Always|g" \
    -e "s|value: \"local-kind\"|value: \"aws-${ENV_NAME}\"|g" \
    -e "s|value: \"-local\"|value: \"${HOST_SUFFIX}\"|g" \
    -e "s|value: \"http\"|value: \"https\"|g" \
    -e "/name: DOMAIN_NAME/{n;s|value: \"[^\"]*\"|value: \"${DOMAIN_NAME}\"|;}" \
    "$ROOT_DIR/kubernetes/portal/deployment.yaml" | kubectl apply -f -

# Apply Shared HTTPS ALB Ingress for all 5 URLs (dev -> *-dev.<domain>, prod -> *.<domain>)
# Uses portable sed (works on macOS without requiring gettext/envsubst)
sed -e "s|\${ACM_CERT_ARN}|${ACM_CERT_ARN}|g" \
    -e "s|\${HOST_SUFFIX}|${HOST_SUFFIX}|g" \
    -e "s|\${DOMAIN_NAME}|${DOMAIN_NAME}|g" \
    "$ROOT_DIR/kubernetes/ingress/aws-ingress.yaml" | kubectl apply -f -

echo "Waiting for Shared ALB hostname..."
ALB_DNS=""
for _ in $(seq 1 30); do
  ALB_DNS="$(kubectl -n jenkins-system get ingress jenkins-aws-ingress -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || true)"
  [ -n "$ALB_DNS" ] && break
  sleep 10
done

if [ -z "$ALB_DNS" ]; then
  echo "[WARN] ALB hostname not ready yet; re-run Route 53 upsert once ALB finishes provisioning."
  exit 1
fi

ALB_ZONE_ID="$(aws elbv2 describe-load-balancers --region "$AWS_REGION" \
  --query "LoadBalancers[?DNSName=='${ALB_DNS}'].CanonicalHostedZoneId | [0]" --output text)"

echo "Creating/updating 5 free Route 53 ALIAS A records -> $ALB_DNS..."
for sub in jenkins argocd grafana prometheus aiops; do
  fqdn="${sub}${HOST_SUFFIX}.${DOMAIN_NAME}"
  aws route53 change-resource-record-sets --hosted-zone-id "$ZONE_ID" --change-batch "{
    \"Changes\": [{
      \"Action\": \"UPSERT\",
      \"ResourceRecordSet\": {
        \"Name\": \"${fqdn}.\",
        \"Type\": \"A\",
        \"AliasTarget\": {
          \"HostedZoneId\": \"${ALB_ZONE_ID}\",
          \"DNSName\": \"${ALB_DNS}\",
          \"EvaluateTargetHealth\": true
        }
      }
    }]
  }" >/dev/null
  echo "  -> https://${fqdn}"
done

echo "=== AWS EKS Bootstrap Complete! All 5 HTTPS URLs are configured ==="
