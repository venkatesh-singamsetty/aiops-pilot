#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "=== JenkinsPilot Local Static & Security Validation ==="

run_step() {
  local label="$1"
  shift
  echo ""
  echo "--- [$label] ---"
  "$@"
}

# 1. Secret scanning
if command -v gitleaks >/dev/null 2>&1; then
  run_step "Gitleaks" gitleaks detect --source . --no-banner --verbose
else
  echo "[WARN] gitleaks not installed; skipping secret scan."
fi

# 2. Terraform checks
if find terraform -name '*.tf' 2>/dev/null | grep -q .; then
  if command -v terraform >/dev/null 2>&1; then
    run_step "Terraform fmt" terraform fmt -check -recursive terraform/
    for dir in terraform/bootstrap terraform/environments/*; do
      if [ -f "$dir/main.tf" ]; then
        run_step "Terraform validate ($dir)" bash -c "cd '$dir' && terraform init -backend=false -input=false >/dev/null && terraform validate"
      fi
    done
  else
    echo "[WARN] terraform not installed; skipping."
  fi

  if command -v tflint >/dev/null 2>&1; then
    run_step "TFLint" tflint --chdir=terraform --recursive
  else
    echo "[WARN] tflint not installed (install via: brew install tflint); skipping."
  fi

  if command -v checkov >/dev/null 2>&1; then
    run_step "Checkov" checkov -d terraform/ --framework terraform --compact
  else
    echo "[WARN] checkov not installed; skipping."
  fi
else
  echo ""
  echo "--- [Terraform] No .tf files present yet; skipping. ---"
fi

# 3. Kubernetes & Helm checks
if [ -d kubernetes ]; then
  if command -v kubeconform >/dev/null 2>&1; then
    manifests=$(find kubernetes/namespaces kubernetes/rbac kubernetes/security -name '*.yaml' 2>/dev/null || true)
    if [ -n "$manifests" ]; then
      run_step "kubeconform" kubeconform -strict -summary $manifests
    fi
  else
    echo "[WARN] kubeconform not installed (install via: brew install kubeconform); skipping."
  fi

  if command -v helm >/dev/null 2>&1; then
    for chart in $(find kubernetes -name 'Chart.yaml' -exec dirname {} \; 2>/dev/null); do
      run_step "Helm lint ($chart)" helm lint "$chart"
    done
  fi
else
  echo ""
  echo "--- [Kubernetes/Helm] No kubernetes/ directory yet; skipping. ---"
fi

# 4. Ansible syntax checks
if find ansible/playbooks -name '*.yml' -o -name '*.yaml' 2>/dev/null | grep -q .; then
  if command -v ansible-playbook >/dev/null 2>&1; then
    for pb in ansible/playbooks/*.yml ansible/playbooks/*.yaml; do
      if [ -f "$pb" ]; then
        run_step "Ansible syntax ($pb)" bash -c "cd ansible && ansible-playbook --syntax-check 'playbooks/$(basename "$pb")'"
      fi
    done
  else
    echo "[WARN] ansible-playbook not installed; skipping."
  fi
else
  echo ""
  echo "--- [Ansible] No playbooks present yet; skipping. ---"
fi

echo ""
echo "=== Local validation completed successfully ==="
