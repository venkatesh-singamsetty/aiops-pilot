#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR/ansible"

: "${BACKUP_PASSPHRASE:?Set BACKUP_PASSPHRASE (min 12 chars) to decrypt the backup archive}"
ansible-playbook playbooks/restore.yml "$@"
