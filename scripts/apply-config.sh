#!/usr/bin/env bash
set -euo pipefail

# Syncs DOMAIN_NAME, GITHUB_OWNER, GITHUB_REPO, GITHUB_TOPIC, and ADMIN_EMAIL
# from aiopspilot.env (and optional gitignored aiopspilot.env.local) into
# all static Kubernetes, Argo CD, Ansible, and Terraform example config files.

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

# shellcheck disable=SC1091
source "$ROOT_DIR/aiopspilot.env"
# shellcheck disable=SC1091
[ -f "$ROOT_DIR/aiopspilot.env.local" ] && source "$ROOT_DIR/aiopspilot.env.local"
if [ -f "$ROOT_DIR/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT_DIR/.env"
  set +a
fi

ADMIN_EMAIL="${ADMIN_EMAIL:-devops@${DOMAIN_NAME}}"

echo "=== Applying AIOpsPilot Configuration ==="
echo "  DOMAIN_NAME  = ${DOMAIN_NAME}"
echo "  GITHUB_OWNER = ${GITHUB_OWNER}"
echo "  GITHUB_REPO  = ${GITHUB_REPO}"
echo "  GITHUB_TOPIC = ${GITHUB_TOPIC}"
echo "  ADMIN_EMAIL  = ${ADMIN_EMAIL}"
echo "  AWS_REGION   = ${AWS_REGION}"
echo ""

# Portable in-place replacement via python3 (works identically on macOS, Linux, and Windows)
python3 - "$DOMAIN_NAME" "$GITHUB_OWNER" "$GITHUB_REPO" "$GITHUB_TOPIC" "$ADMIN_EMAIL" "$AWS_REGION" <<'PYEOF'
import pathlib, re, sys

domain, gh_owner, gh_repo, gh_topic, admin_email, aws_region = sys.argv[1:]

def update(rel_path, replacements):
    p = pathlib.Path(rel_path)
    if not p.exists():
        return
    text = p.read_text()
    new_text = text
    for pattern, repl in replacements:
        new_text = re.sub(pattern, repl, new_text, flags=re.MULTILINE)
    if new_text != text:
        p.write_text(new_text)
        print(f"  [updated] {rel_path}")
    else:
        print(f"  [unchanged] {rel_path}")

# 1. Local Ingress (all 5 *-local URLs)
update("kubernetes/ingress/local-ingress.yaml", [
    (r"(host:\s*(?:jenkins|argocd|grafana|prometheus|aiops)-local\.)[^\s]+", rf"\g<1>{domain}"),
])
update("kubernetes/portal/deployment.yaml", [
    (r'(name:\s*DOMAIN_NAME\n\s*value:\s*")[^"]+"', rf'\g<1>{domain}"'),
])

# 2. Jenkins base image repo & controller overlays (local, dev, prod)
update("kubernetes/jenkins/base/values.yaml", [
    (r'(repository:\s*")[^/]+(/aiops-pilot-jenkins")', rf'\g<1>{gh_owner}\g<2>'),
])
update("kubernetes/jenkins/controllers/controller-main/values-local.yaml", [
    (r'(value:\s*")http://jenkins-local\.[^/]+/"', rf'\g<1>http://jenkins-local.{domain}/"'),
    (r'(name:\s*GITHUB_OWNER\n\s*value:\s*")[^"]+"', rf'\g<1>{gh_owner}"'),
    (r'(name:\s*GITHUB_TOPIC\n\s*value:\s*")[^"]+"', rf'\g<1>{gh_topic}"'),
    (r'(name:\s*ADMIN_EMAIL\n\s*value:\s*")[^"]+"', rf'\g<1>{admin_email}"'),
])
update("kubernetes/jenkins/controllers/controller-main/values-dev.yaml", [
    (r'(value:\s*")https://jenkins-dev\.[^/]+/"', rf'\g<1>https://jenkins-dev.{domain}/"'),
    (r'(name:\s*GITHUB_OWNER\n\s*value:\s*")[^"]+"', rf'\g<1>{gh_owner}"'),
    (r'(name:\s*GITHUB_TOPIC\n\s*value:\s*")[^"]+"', rf'\g<1>{gh_topic}"'),
    (r'(name:\s*ADMIN_EMAIL\n\s*value:\s*")[^"]+"', rf'\g<1>{admin_email}"'),
])
update("kubernetes/jenkins/controllers/controller-main/values-prod.yaml", [
    (r'(value:\s*")https://jenkins\.[^/]+/"', rf'\g<1>https://jenkins.{domain}/"'),
    (r'(name:\s*GITHUB_OWNER\n\s*value:\s*")[^"]+"', rf'\g<1>{gh_owner}"'),
    (r'(name:\s*GITHUB_TOPIC\n\s*value:\s*")[^"]+"', rf'\g<1>{gh_topic}"'),
    (r'(name:\s*ADMIN_EMAIL\n\s*value:\s*")[^"]+"', rf'\g<1>{admin_email}"'),
])

# 3. Argo CD Applications (Jenkins + Observability across local, dev, prod)
for env in ("local", "dev", "prod"):
    for app in ("jenkins", "observability"):
        update(f"kubernetes/argocd/applications/{app}-{env}.yaml", [
            (r"(repoURL:\s*https://github\.com/)[^/]+/[^.\s]+(\.git)", rf"\g<1>{gh_owner}/{gh_repo}\g<2>"),
        ])

# 4. Ansible inventories (local, dev, prod)
update("ansible/inventory/local/hosts.ini", [
    (r"(jenkins_url=http://jenkins-local\.)[^\s]+", rf"\g<1>{domain}"),
])
update("ansible/inventory/aws/dev.ini", [
    (r"(jenkins_url=https://jenkins-dev\.)[^\s]+", rf"\g<1>{domain}"),
    (r"(aws_region=)[^\s]+", rf"\g<1>{aws_region}"),
])
update("ansible/inventory/aws/prod.ini", [
    (r"(jenkins_url=https://jenkins\.)[^\s]+", rf"\g<1>{domain}"),
    (r"(aws_region=)[^\s]+", rf"\g<1>{aws_region}"),
])

# 5. Terraform environment tfvars examples (dev, prod)
update("terraform/environments/dev.tfvars.example", [
    (r'(domain_name\s*=\s*")[^"]+"', rf'\g<1>{domain}"'),
    (r'(aws_region\s*=\s*")[^"]+"', rf'\g<1>{aws_region}"'),
])
update("terraform/environments/prod.tfvars.example", [
    (r'(domain_name\s*=\s*")[^"]+"', rf'\g<1>{domain}"'),
    (r'(aws_region\s*=\s*")[^"]+"', rf'\g<1>{aws_region}"'),
])
PYEOF

echo ""
echo "=== Done! Your local /etc/hosts entries for Kind are: ==="
echo "127.0.0.1 jenkins-local.${DOMAIN_NAME}"
echo "127.0.0.1 argocd-local.${DOMAIN_NAME}"
echo "127.0.0.1 grafana-local.${DOMAIN_NAME}"
echo "127.0.0.1 prometheus-local.${DOMAIN_NAME}"
echo "127.0.0.1 aiops-local.${DOMAIN_NAME}"
