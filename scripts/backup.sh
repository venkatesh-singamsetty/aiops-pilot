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

: "${BACKUP_PASSPHRASE:?Set BACKUP_PASSPHRASE in .env or shell (min 12 chars, outside Git) before running backup.sh}"
ansible-playbook playbooks/jenkins-backup.yml "$@"
