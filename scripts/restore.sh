#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
if [ -f "$ROOT_DIR/.env" ]; then
  set -a
  # shellcheck disable=SC1091
  source "$ROOT_DIR/.env"
  set +a
fi
cd "$ROOT_DIR/ansible"

: "${BACKUP_PASSPHRASE:?Set BACKUP_PASSPHRASE in .env or shell (min 12 chars) to decrypt the backup archive}"
EXTRA_ARGS=()
if [ -n "${JENKINS_URL:-}" ]; then
  EXTRA_ARGS+=(-e "jenkins_url=${JENKINS_URL}")
elif [ -n "${DOMAIN_NAME:-}" ]; then
  EXTRA_ARGS+=(-e "jenkins_url=http://jenkins-local.${DOMAIN_NAME}")
fi
[ -n "${BACKUP_TARGET:-}" ] && EXTRA_ARGS+=(-e "backup_target=${BACKUP_TARGET}")
[ -n "${BACKUP_S3_BUCKET:-}" ] && EXTRA_ARGS+=(-e "s3_bucket=${BACKUP_S3_BUCKET}")
[ -n "${BACKUP_FILE:-}" ] && EXTRA_ARGS+=(-e "backup_file=${BACKUP_FILE}")
ansible-playbook playbooks/jenkins-restore.yml "${EXTRA_ARGS[@]}" "$@"
