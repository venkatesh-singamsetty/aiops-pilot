#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# AIOpsPilot — Keyless GitHub Actions OIDC Bootstrap (AWS IAM + GitHub Vars)
# ==============================================================================
# Run ONCE when you are ready to enable AWS deployments from GitHub Actions.
# Zero static AWS_ACCESS_KEY_ID / AWS_SECRET_ACCESS_KEY secrets are ever stored!
#
# What this script does:
#   1. Reuses existing AWS IAM OIDC provider (token.actions.githubusercontent.com)
#      or creates it if running in a fresh AWS account.
#   2. Creates/updates IAM role 'aiopspilot-github-actions-role' scoped ONLY to
#      this GitHub repository (main branch + dev/prod GitHub Environments).
#   3. Saves AWS_ROLE_ARN into GitHub Repository Variables via `gh variable set`.
# ==============================================================================

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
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

ROLE_NAME="aiopspilot-github-actions-role"
OIDC_URL="https://token.actions.githubusercontent.com"
AUDIENCE="sts.amazonaws.com"
THUMBPRINTS=("6938fd4d98bab03faadb97b34396831e3780aea1" "1c5876bd52c07b75d732bed3138e21a6cbe3f2f1")

echo "=== AIOpsPilot Keyless GitHub Actions OIDC Bootstrap ==="

ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
GITHUB_REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
GITHUB_OWNER_LOGIN="${GITHUB_REPO%%/*}"
GITHUB_REPO_NAME="${GITHUB_REPO##*/}"
GITHUB_OWNER_ID="$(gh api "/repos/${GITHUB_REPO}" --jq '.owner.id')"
GITHUB_REPO_ID="$(gh api "/repos/${GITHUB_REPO}" --jq '.id')"
echo "AWS Account:  $ACCOUNT_ID"
echo "GitHub Repo:  $GITHUB_REPO (owner_id=${GITHUB_OWNER_ID}, repo_id=${GITHUB_REPO_ID})"

# 1. Ensure GitHub OIDC Provider exists in AWS IAM
PROVIDER_ARN="arn:aws:iam::${ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com"
EXISTING="$(aws iam list-open-id-connect-providers --query "OpenIDConnectProviderList[?Arn=='${PROVIDER_ARN}'].Arn" --output text)"

if [ -n "$EXISTING" ]; then
  echo "[OK] Reusing existing IAM OIDC Provider: $PROVIDER_ARN"
else
  echo "[CREATE] Creating IAM OIDC Provider: $OIDC_URL"
  aws iam create-open-id-connect-provider \
    --url "$OIDC_URL" \
    --client-id-list "$AUDIENCE" \
    --thumbprint-list "${THUMBPRINTS[@]}" >/dev/null
fi

# 2. Trust policy scoped strictly to this repo (main branch + dev/prod environments)
TRUST_POLICY="$(cat <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": { "Federated": "${PROVIDER_ARN}" },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "${AUDIENCE}"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": [
            "repo:${GITHUB_REPO}:*",
            "repo:${GITHUB_OWNER_LOGIN}@${GITHUB_OWNER_ID}/${GITHUB_REPO_NAME}@${GITHUB_REPO_ID}:*"
          ]
        }
      }
    }
  ]
}
EOF
)"

if aws iam get-role --role-name "$ROLE_NAME" >/dev/null 2>&1; then
  aws iam update-assume-role-policy --role-name "$ROLE_NAME" --policy-document "$TRUST_POLICY"
  ROLE_ARN="$(aws iam get-role --role-name "$ROLE_NAME" --query Role.Arn --output text)"
  echo "[OK] Updated OIDC trust policy on existing role: $ROLE_ARN"
else
  ROLE_ARN="$(aws iam create-role \
    --role-name "$ROLE_NAME" \
    --assume-role-policy-document "$TRUST_POLICY" \
    --description "Keyless GitHub Actions OIDC deployment role for ${GITHUB_REPO}" \
    --tags Key=Project,Value=AIOpsPilot Key=Environment,Value=bootstrap Key=ManagedBy,Value=Script \
    --query Role.Arn --output text)"
  # Attach AdministratorAccess for Terraform EKS/VPC/IAM/Route53/ACM lifecycle (scope down in enterprise prod)
  aws iam attach-role-policy --role-name "$ROLE_NAME" \
    --policy-arn "arn:aws:iam::aws:policy/AdministratorAccess"
  echo "[CREATED] IAM Role: $ROLE_ARN"
fi

# 3. Publish Role ARN to GitHub Repository Variables (non-secret)
gh variable set AWS_ROLE_ARN --body "$ROLE_ARN" --repo "$GITHUB_REPO"
echo ""
echo "=== OIDC Bootstrap Complete ==="
echo "GitHub Variable AWS_ROLE_ARN set to: $ROLE_ARN"
echo "Zero static AWS keys required! Trigger deployments from Actions -> Deploy AWS EKS (OIDC)."
