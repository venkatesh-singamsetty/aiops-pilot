#!/usr/bin/env bash
set -euo pipefail

# Switch kubectl between AIOpsPilot clusters: local (Kind), dev (EKS), prod (EKS).
# Usage: ./scripts/kctx.sh local|dev|prod|status
# Tip:   alias k-local='./scripts/kctx.sh local'  (add dev/prod the same way)

AWS_REGION="${AWS_REGION:-us-east-1}"

case "${1:-status}" in
  local)
    kubectl config use-context kind-aiopspilot-local
    ;;
  dev | prod)
    CLUSTER="aiopspilot-$1-eks"
    CTX="arn:aws:eks:${AWS_REGION}:$(aws sts get-caller-identity --query Account --output text):cluster/${CLUSTER}"
    # Add/refresh the kubeconfig entry only if this context is missing
    kubectl config get-contexts -o name | grep -qx "$CTX" ||
      aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER" >/dev/null
    kubectl config use-context "$CTX"
    ;;
  status)
    echo "Current: $(kubectl config current-context)"
    kubectl config get-contexts
    exit 0
    ;;
  *)
    echo "Usage: $0 local|dev|prod|status" >&2
    exit 1
    ;;
esac

echo "Switched to: $(kubectl config current-context)"
kubectl get nodes
