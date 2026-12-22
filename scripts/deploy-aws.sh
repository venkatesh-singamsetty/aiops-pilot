#!/usr/bin/env bash
set -euo pipefail

# Gated AWS EKS deployment wrapper — requires explicit interactive approval.
ENV_NAME="${1:-dev}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TF_DIR="$ROOT_DIR/terraform/stack"
VAR_FILE="$ROOT_DIR/terraform/environments/${ENV_NAME}.tfvars"
BACKEND_FILE="$ROOT_DIR/terraform/environments/${ENV_NAME}.backend.hcl"

if [ ! -f "$VAR_FILE" ]; then
  echo "[ERROR] Missing ${VAR_FILE}. Copy terraform/environments/${ENV_NAME}.tfvars.example -> ${ENV_NAME}.tfvars first."
  exit 1
fi

cd "$TF_DIR"

echo "=== AIOpsPilot AWS EKS Deployment (Gated: ${ENV_NAME}) ==="
echo "Review docs/security_and_cost.md (~0.96 USD / 4h (~1.92 USD / 8h) demo default estimate) before proceeding."
read -r -p "Type 'DEPLOY-AWS' to run terraform init/plan/apply for '${ENV_NAME}': " CONFIRM
if [ "$CONFIRM" != "DEPLOY-AWS" ]; then
  echo "Aborted. No AWS resources were created."
  exit 1
fi

if [ -f "$BACKEND_FILE" ]; then
  terraform init -reconfigure -backend-config="$BACKEND_FILE"
else
  terraform init -reconfigure
fi

terraform plan -var-file="$VAR_FILE" -out=tfplan
read -r -p "Review plan above. Type 'APPLY' to create AWS resources: " APPLY_CONFIRM
if [ "$APPLY_CONFIRM" != "APPLY" ]; then
  rm -f tfplan
  echo "Aborted before apply."
  exit 1
fi

terraform apply tfplan
rm -f tfplan
