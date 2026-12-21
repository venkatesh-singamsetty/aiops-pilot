#!/usr/bin/env bash
set -euo pipefail

# JenkinsPilot macOS Tool Setup & Version Check Script
# Usage:
#   ./scripts/setup-tools-macos.sh              # Install missing tools via Homebrew + print versions
#   ./scripts/setup-tools-macos.sh --check-only # Only print installed versions

CHECK_ONLY=false
if [[ "${1:-}" == "--check-only" ]]; then
  CHECK_ONLY=true
fi

BREW_PACKAGES=(
  kind
  kubectl
  helm
  terraform
  tflint
  kubeconform
  checkov
  gitleaks
  ansible
  awscli
)

echo "=== JenkinsPilot macOS Tool Setup ==="

if [[ "$CHECK_ONLY" == "false" ]]; then
  if ! command -v brew >/dev/null 2>&1; then
    echo "[ERROR] Homebrew is required: https://brew.sh"
    exit 1
  fi
  for pkg in "${BREW_PACKAGES[@]}"; do
    if ! command -v "$pkg" >/dev/null 2>&1 && ! brew list "$pkg" >/dev/null 2>&1; then
      echo "[INSTALL] brew install $pkg..."
      brew install "$pkg"
    fi
  done
fi

echo ""
echo "=== Installed Tool Versions ==="
print_ver() {
  local name="$1"
  shift
  if command -v "$name" >/dev/null 2>&1; then
    printf "%-13s: %s\n" "$name" "$("$@" 2>&1 | head -n 1)"
  else
    printf "%-13s: NOT INSTALLED\n" "$name"
  fi
}

print_ver docker      docker --version
print_ver kind        kind version
print_ver kubectl     kubectl version --client
print_ver helm        helm version --short
print_ver terraform   terraform version
print_ver tflint      tflint --version
print_ver kubeconform kubeconform -v
print_ver checkov     checkov --version
print_ver gitleaks    gitleaks version
print_ver ansible     ansible --version
print_ver python3     python3 --version
print_ver aws         aws --version
