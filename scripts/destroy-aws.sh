#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "=== JenkinsPilot Safe AWS Teardown ==="
echo "Step 1: Running pre-destroy safety checks..."
"$ROOT_DIR/scripts/pre-destroy-check.sh"

echo ""
ENV_NAME="${1:-dev}"
echo "Step 2: Ensure Kubernetes Ingress / LoadBalancer resources are deleted first (prevents orphaned ALBs)."
read -r -p "Type 'DESTROY-AWS' to run terraform destroy in terraform/environments/${ENV_NAME}: " CONFIRM
if [ "$CONFIRM" != "DESTROY-AWS" ]; then
  echo "Aborted."
  exit 1
fi

cd "$ROOT_DIR/terraform/environments/${ENV_NAME}"
terraform destroy

echo ""
echo "Step 3: Running post-teardown orphan resource audit..."
"$ROOT_DIR/scripts/cost-check.sh"
