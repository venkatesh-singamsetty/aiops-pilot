#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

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
DOMAIN_NAME="${DOMAIN_NAME:-example.com}"
ADMIN_EMAIL="${ADMIN_EMAIL:-devops@${DOMAIN_NAME}}"
GITHUB_OWNER="${GITHUB_OWNER:-venkatesh-singamsetty}"
GITHUB_TOPIC="${GITHUB_TOPIC:-aiopspilot}"

CLUSTER_NAME="aiopspilot-local"
JENKINS_CHART_VERSION="5.15.20"

echo "=== AIOpsPilot Local Up (Kind - Profile 1: Core Jenkins + CasC) ==="

if ! docker info >/dev/null 2>&1; then
  echo "[ERROR] Docker is not running. Start Docker Desktop (capped at 6 GB RAM / 4 CPUs) and re-run."
  exit 1
fi

if ! kind get clusters 2>/dev/null | grep -qx "$CLUSTER_NAME"; then
  echo "Creating Kind cluster '$CLUSTER_NAME'..."
  kind create cluster --config kubernetes/kind-config.yaml
else
  echo "Kind cluster '$CLUSTER_NAME' already exists."
fi

kubectl config use-context "kind-${CLUSTER_NAME}" >/dev/null

echo "Applying namespaces, RBAC, NetworkPolicies, and local Ingress..."
kubectl apply -f kubernetes/namespaces/namespaces.yaml
kubectl apply -f kubernetes/rbac/jenkins-rbac.yaml
kubectl apply -f kubernetes/security/network-policies.yaml

# Install lightweight Kind Nginx Ingress Controller (port 80 -> clean URLs without port numbers)
if ! kubectl get ns ingress-nginx >/dev/null 2>&1; then
  echo "Installing ingress-nginx for Kind..."
  kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.12.1/deploy/static/provider/kind/deploy.yaml
fi
kubectl -n ingress-nginx rollout status deployment/ingress-nginx-controller --timeout=120s
sed -E "s#(host:[[:space:]]*(jenkins|argocd|grafana|prometheus|aiops)-local\.)[^[:space:]]+#\1${DOMAIN_NAME}#g" \
  kubernetes/ingress/local-ingress.yaml | kubectl apply -f -

# Create/sync Jenkins & Grafana admin secrets outside Git from .env (or random fallback)
ADMIN_USER="${PLATFORM_ADMIN_USER:-admin}"
if [ -n "${JENKINS_ADMIN_PASSWORD:-}" ]; then
  kubectl -n jenkins-system create secret generic jenkins-admin-credentials \
    --from-literal=jenkins-admin-user="$ADMIN_USER" \
    --from-literal=jenkins-admin-password="$JENKINS_ADMIN_PASSWORD" \
    --dry-run=client -o yaml | kubectl apply -f -
  echo "Configured local Secret 'jenkins-admin-credentials' (user: ${ADMIN_USER})."
elif ! kubectl -n jenkins-system get secret jenkins-admin-credentials >/dev/null 2>&1; then
  ADMIN_PASS="$(openssl rand -base64 16 | tr -dc 'A-Za-z0-9' | head -c 16)"
  kubectl -n jenkins-system create secret generic jenkins-admin-credentials \
    --from-literal=jenkins-admin-user="$ADMIN_USER" \
    --from-literal=jenkins-admin-password="$ADMIN_PASS"
  echo "Created local Secret 'jenkins-admin-credentials' (user: ${ADMIN_USER}, random password)."
fi

if [ -n "${GRAFANA_ADMIN_PASSWORD:-}" ]; then
  kubectl -n observability create secret generic grafana-admin-credentials \
    --from-literal=admin-user="$ADMIN_USER" \
    --from-literal=admin-password="$GRAFANA_ADMIN_PASSWORD" \
    --dry-run=client -o yaml | kubectl apply -f -
elif ! kubectl -n observability get secret grafana-admin-credentials >/dev/null 2>&1; then
  GRAFANA_PASS="$(openssl rand -base64 16 | tr -dc 'A-Za-z0-9' | head -c 16)"
  kubectl -n observability create secret generic grafana-admin-credentials \
    --from-literal=admin-user="$ADMIN_USER" \
    --from-literal=admin-password="$GRAFANA_PASS"
fi

# Create optional GitHub token Secret outside Git for scanning private/public repos by topic
if ! kubectl -n jenkins-system get secret jenkins-github-credentials >/dev/null 2>&1; then
  GH_TOK="${GITHUB_TOKEN:-${GH_PAT:-$(gh auth token 2>/dev/null || true)}}"
  if [ -n "$GH_TOK" ]; then
    kubectl -n jenkins-system create secret generic jenkins-github-credentials --from-literal=token="$GH_TOK"
    echo "Created local Secret 'jenkins-github-credentials' from .env/GitHub CLI (outside Git)."
  fi
fi

echo "Adding Jenkins Helm repo..."
helm repo add jenkins https://charts.jenkins.io >/dev/null 2>&1 || true
helm repo update jenkins >/dev/null

echo "Deploying Jenkins Controller (chart ${JENKINS_CHART_VERSION}) with reusable CasC..."
# Store cluster-specific URLs/settings in a ConfigMap so Argo CD selfHeal never overwrites them with example.com
kubectl -n jenkins-system create configmap jenkins-env-config \
  --from-literal=JENKINS_EXTERNAL_URL="http://jenkins-local.${DOMAIN_NAME}/" \
  --from-literal=GRAFANA_EXTERNAL_URL="http://grafana-local.${DOMAIN_NAME}" \
  --from-literal=ADMIN_EMAIL="${ADMIN_EMAIL}" \
  --from-literal=GITHUB_OWNER="${GITHUB_OWNER}" \
  --from-literal=GITHUB_TOPIC="${GITHUB_TOPIC}" \
  --dry-run=client -o yaml | kubectl apply -f -

helm upgrade --install jenkins-controller jenkins/jenkins \
  --namespace jenkins-system \
  --version "$JENKINS_CHART_VERSION" \
  -f kubernetes/jenkins/base/values.yaml \
  -f kubernetes/jenkins/controllers/controller-main/values-local.yaml \
  --set-file controller.JCasC.configScripts.aiopspilot=kubernetes/jenkins/base/casc/jenkins.yaml \
  --wait --timeout 8m

echo ""
echo "=== AIOpsPilot Profile 1 is Ready ==="
echo "Jenkins URL:     http://jenkins-local.${DOMAIN_NAME}"
echo "Argo CD URL:     http://argocd-local.${DOMAIN_NAME}"
echo "Grafana URL:     http://grafana-local.${DOMAIN_NAME}"
echo "Prometheus URL:  http://prometheus-local.${DOMAIN_NAME}"
echo "AIOps Portal:    http://aiops-local.${DOMAIN_NAME}"
echo "  (Add jenkins-local/argocd-local/grafana-local/prometheus-local/aiops-local.${DOMAIN_NAME} -> 127.0.0.1 in /etc/hosts)"
echo ""
echo "Retrieve Jenkins admin password:"
echo "  kubectl -n jenkins-system get secret jenkins-admin-credentials -o jsonpath='{.data.jenkins-admin-password}' | base64 -d; echo"
