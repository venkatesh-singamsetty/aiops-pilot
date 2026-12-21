#!/usr/bin/env bash
set -euo pipefail

# Gated AWS EKS deployment wrapper — requires explicit interactive approval.
ENV_NAME="${1:-dev}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR/terraform/environments/${ENV_NAME}"

echo "=== JenkinsPilot AWS EKS Deployment (Gated: ${ENV_NAME}) ==="
echo "Review docs/security_and_cost.md (~1.60 USD / 8h demo default estimate) before proceeding."
read -r -p "Type 'DEPLOY-AWS' to run terraform init/plan/apply: " CONFIRM
if [ "$CONFIRM" != "DEPLOY-AWS" ]; then
  echo "Aborted. No AWS resources were created."
  exit 1
fi

terraform init
terraform plan -out=tfplan
read -r -p "Review plan above. Type 'APPLY' to create AWS resources: " APPLY_CONFIRM
if [ "$APPLY_CONFIRM" != "APPLY" ]; then
  rm -f tfplan
  echo "Aborted before apply."
  exit 1
fi

terraform apply tfplan
rm -f tfplan
