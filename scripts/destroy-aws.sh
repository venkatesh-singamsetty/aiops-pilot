#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_NAME="${1:-dev}"
TF_DIR="$ROOT_DIR/terraform/stack"
VAR_FILE="$ROOT_DIR/terraform/environments/${ENV_NAME}.tfvars"
BACKEND_FILE="$ROOT_DIR/terraform/environments/${ENV_NAME}.backend.hcl"

echo "=== AIOpsPilot Safe AWS Teardown (${ENV_NAME}) ==="
echo "Step 1: Running pre-destroy safety checks..."
"$ROOT_DIR/scripts/pre-destroy-check.sh"

echo ""
echo "Step 2: Ensure Kubernetes Ingress / LoadBalancer resources are deleted first (prevents orphaned ALBs)."
read -r -p "Type 'DESTROY-AWS' to run terraform destroy for '${ENV_NAME}': " CONFIRM
if [ "$CONFIRM" != "DESTROY-AWS" ]; then
  echo "Aborted."
  exit 1
fi

cd "$TF_DIR"
if [ -f "$BACKEND_FILE" ]; then
  terraform init -reconfigure -backend-config="$BACKEND_FILE"
fi
terraform destroy -var-file="$VAR_FILE"

echo ""
echo "Step 3: Running post-teardown orphan resource audit..."
"$ROOT_DIR/scripts/cost-check.sh"
