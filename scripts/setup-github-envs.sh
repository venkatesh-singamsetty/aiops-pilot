#!/usr/bin/env bash
set -euo pipefail

# ==============================================================================
# AIOpsPilot — Configure GitHub Environments (dev / prod) & Variables
# ==============================================================================
# Creates ZERO AWS resources. Configures only GitHub repository settings:
#   - GitHub Environments: 'dev' and 'prod'
#   - Repository Variables: DOMAIN_NAME, AWS_REGION, TF_STATE_BUCKET, ADMIN_IP_CIDR (optional)
#   - Environment Variables: ENV_NAME, JENKINS_HOSTNAME (per dev/prod)
#   - Optional Secrets (from gitignored `.env` or shell):
#       GH_PAT, BUDGET_ALERT_EMAIL, BACKUP_PASSPHRASE, OPENAI_API_KEY, SLACK_WEBHOOK_URL
# ==============================================================================

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck disable=SC1091
[ -f "$ROOT_DIR/aiopspilot.env" ] && source "$ROOT_DIR/aiopspilot.env"
# shellcheck disable=SC1091
[ -f "$ROOT_DIR/aiopspilot.env.local" ] && source "$ROOT_DIR/aiopspilot.env.local"
# Load optional gitignored local secrets (.env) without committing them to Git
if [ -f "$ROOT_DIR/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT_DIR/.env"
  set +a
fi

GITHUB_REPO="$(gh repo view --json nameWithOwner -q .nameWithOwner)"
AWS_ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text 2>/dev/null || echo "000000000000")"
TF_STATE_BUCKET="${TF_STATE_BUCKET:-aiopspilot-tf-state-${AWS_ACCOUNT_ID}}"

echo "=== Configuring GitHub Environments & Variables for ${GITHUB_REPO} (Zero AWS Resources) ==="

# 1. Create GitHub Environments:
#    - dev:  deployable from any branch
#    - prod: restricted to 'main' branch only
gh api --method PUT "repos/${GITHUB_REPO}/environments/dev" \
  -F deployment_branch_policy=null >/dev/null
echo "  [env] Created/verified GitHub Environment: dev (any branch)"

gh api --method PUT "repos/${GITHUB_REPO}/environments/prod" \
  --input - >/dev/null <<'EOF'
{
  "deployment_branch_policy": {
    "protected_branches": false,
    "custom_branch_policies": true
  }
}
EOF
if ! gh api "repos/${GITHUB_REPO}/environments/prod/deployment-branch-policies" --jq '.branch_policies[].name' 2>/dev/null | grep -qx "main"; then
  gh api --method POST "repos/${GITHUB_REPO}/environments/prod/deployment-branch-policies" \
    -f name="main" -f type="branch" >/dev/null
fi
echo "  [env] Created/verified GitHub Environment: prod (main branch only)"

# 1b. Configure Branch Protection Rules on 'main'
gh api --method PUT "repos/${GITHUB_REPO}/branches/main/protection" \
  -H "Accept: application/vnd.github+json" \
  --input - >/dev/null <<'EOF'
{
  "required_status_checks": {
    "strict": true,
    "contexts": [
      "Gitleaks Secret Scan",
      "Terraform fmt, validate, TFLint & Checkov",
      "Helm Lint & Kubernetes Manifest Validation",
      "Ansible Syntax Check"
    ]
  },
  "enforce_admins": false,
  "required_pull_request_reviews": {
    "dismiss_stale_reviews": true,
    "require_code_owner_reviews": false,
    "required_approving_review_count": 0
  },
  "restrictions": null,
  "required_conversation_resolution": true,
  "allow_force_pushes": false,
  "allow_deletions": false
}
EOF
echo "  [branch] Configured branch protection on 'main' (PR + 4 CI checks + no force-push/delete)"

# 1c. Lightweight protection on long-lived 'develop' so delete_branch_on_merge never auto-deletes it
if gh api "repos/${GITHUB_REPO}/branches/develop" >/dev/null 2>&1; then
  gh api --method PUT "repos/${GITHUB_REPO}/branches/develop/protection" \
    -H "Accept: application/vnd.github+json" \
    --input - >/dev/null <<'EOF'
{
  "required_status_checks": null,
  "enforce_admins": false,
  "required_pull_request_reviews": null,
  "restrictions": null,
  "allow_force_pushes": false,
  "allow_deletions": false
}
EOF
  echo "  [branch] Protected long-lived 'develop' against accidental auto-deletion (allow_deletions: false)"
fi

# 2. Set Repository Variables (synced from aiopspilot.env / aiopspilot.env.local / .env)
gh variable set DOMAIN_NAME --body "$DOMAIN_NAME" --repo "$GITHUB_REPO"
gh variable set AWS_REGION --body "$AWS_REGION" --repo "$GITHUB_REPO"
gh variable set TF_STATE_BUCKET --body "$TF_STATE_BUCKET" --repo "$GITHUB_REPO"
echo "  [vars] Set repo vars: DOMAIN_NAME=${DOMAIN_NAME}, AWS_REGION=${AWS_REGION}, TF_STATE_BUCKET=${TF_STATE_BUCKET}"
if [ -n "${ADMIN_IP_CIDR:-}" ]; then
  gh variable set ADMIN_IP_CIDR --body "$ADMIN_IP_CIDR" --repo "$GITHUB_REPO"
  echo "  [vars] Set repo var: ADMIN_IP_CIDR=${ADMIN_IP_CIDR}"
fi
if [ -n "${PLATFORM_ADMIN_USER:-}" ]; then
  gh variable set PLATFORM_ADMIN_USER --body "$PLATFORM_ADMIN_USER" --repo "$GITHUB_REPO"
  echo "  [vars] Set repo var: PLATFORM_ADMIN_USER=${PLATFORM_ADMIN_USER}"
fi
if [ -n "${DEMO_USER:-}" ]; then
  gh variable set DEMO_USER --body "$DEMO_USER" --repo "$GITHUB_REPO"
  echo "  [vars] Set repo var: DEMO_USER=${DEMO_USER}"
fi

# 3. Set Environment-Specific Variables
gh variable set ENV_NAME --env dev --body "dev" --repo "$GITHUB_REPO"
gh variable set JENKINS_HOSTNAME --env dev --body "jenkins-dev.${DOMAIN_NAME}" --repo "$GITHUB_REPO"
gh variable set ENV_NAME --env prod --body "prod" --repo "$GITHUB_REPO"
gh variable set JENKINS_HOSTNAME --env prod --body "jenkins.${DOMAIN_NAME}" --repo "$GITHUB_REPO"
echo "  [vars] Set dev & prod environment variables"

# 4. Set Optional Secrets if present in `.env` or current shell (never hardcoded)
if [ -n "${GH_PAT:-}" ]; then
  gh secret set GH_PAT --body "$GH_PAT" --repo "$GITHUB_REPO"
  echo "  [secret] Set GH_PAT"
elif GH_CLI_TOK="$(gh auth token 2>/dev/null || true)" && [ -n "$GH_CLI_TOK" ]; then
  gh secret set GH_PAT --body "$GH_CLI_TOK" --repo "$GITHUB_REPO"
  echo "  [secret] Set GH_PAT from authenticated gh CLI"
fi

if [ -n "${BUDGET_ALERT_EMAIL:-}" ]; then
  gh secret set BUDGET_ALERT_EMAIL --body "$BUDGET_ALERT_EMAIL" --repo "$GITHUB_REPO"
  echo "  [secret] Set BUDGET_ALERT_EMAIL"
fi

if [ -n "${BACKUP_PASSPHRASE:-}" ]; then
  gh secret set BACKUP_PASSPHRASE --body "$BACKUP_PASSPHRASE" --repo "$GITHUB_REPO"
  echo "  [secret] Set BACKUP_PASSPHRASE"
fi

if [ -n "${OPENAI_API_KEY:-}" ]; then
  gh secret set OPENAI_API_KEY --body "$OPENAI_API_KEY" --repo "$GITHUB_REPO"
  echo "  [secret] Set OPENAI_API_KEY"
fi

if [ -n "${SLACK_WEBHOOK_URL:-}" ]; then
  gh secret set SLACK_WEBHOOK_URL --body "$SLACK_WEBHOOK_URL" --repo "$GITHUB_REPO"
  echo "  [secret] Set SLACK_WEBHOOK_URL"
fi

if [ -n "${JENKINS_ADMIN_PASSWORD:-}" ]; then
  gh secret set JENKINS_ADMIN_PASSWORD --body "$JENKINS_ADMIN_PASSWORD" --repo "$GITHUB_REPO"
  echo "  [secret] Set JENKINS_ADMIN_PASSWORD"
fi

if [ -n "${GRAFANA_ADMIN_PASSWORD:-}" ]; then
  gh secret set GRAFANA_ADMIN_PASSWORD --body "$GRAFANA_ADMIN_PASSWORD" --repo "$GITHUB_REPO"
  echo "  [secret] Set GRAFANA_ADMIN_PASSWORD"
fi

if [ -n "${ARGOCD_ADMIN_PASSWORD:-}" ]; then
  gh secret set ARGOCD_ADMIN_PASSWORD --body "$ARGOCD_ADMIN_PASSWORD" --repo "$GITHUB_REPO"
  echo "  [secret] Set ARGOCD_ADMIN_PASSWORD"
fi

if [ -n "${DEMO_PASSWORD:-}" ]; then
  gh secret set DEMO_PASSWORD --body "$DEMO_PASSWORD" --repo "$GITHUB_REPO"
  echo "  [secret] Set DEMO_PASSWORD"
fi

echo ""
echo "=== GitHub Setup Complete (Zero AWS Resources Created) ==="
echo "Verify at: https://github.com/${GITHUB_REPO}/settings/secrets/actions"
echo "Next (only when you approve AWS): run ./scripts/bootstrap-oidc.sh to create AWS IAM OIDC role & set AWS_ROLE_ARN."
