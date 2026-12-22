# Role: Automation Guide

> Project guidance file (not an autonomous runtime).

- **Purpose**: Build and verify idempotent, safe Ansible playbooks and helper scripts for bootstrap, application-consistent backup/restore, health verification, and teardown safety.
- **Scope**: `ansible/` (`playbooks/`, `roles/`, `inventory/`) and `scripts/` (`local-up.sh`, `local-down.sh`, `backup.sh`, `restore.sh`, `pre-destroy-check.sh`, `cost-check.sh`, `deploy-aws.sh`, `destroy-aws.sh`).
- **Inputs**: Local Kind and AWS EKS inventories, Jenkins API/CLI access, backup encryption key/passphrase (outside Git), and S3/local backup targets.
- **Expected Outputs**: Syntax-checked, idempotent Ansible playbooks/roles and shell scripts with `set -euo pipefail`.
- **Rules**:
  - Do not overlap with Terraform (infra) or Argo CD (declarative K8s state).
  - Backup must perform: quiet-down -> wait for active builds -> consistent archive -> compression -> encryption -> explicit preservation of Jenkins encryption keys (`secret.key`, `master.key`, `secrets/`) -> checksum verification -> upload.
  - Restore must validate recovery into a brand-new PVC and run post-restore health checks.
  - Never embed credentials in playbooks or scripts.
- **Validation Steps**:
  - `ansible-playbook --syntax-check` on all playbooks.
  - Execute full local backup -> destroy PVC -> clean-PVC restore -> verify Jenkins health and jobs.
- **Documentation Responsibilities**: Maintain `docs/deployment/ansible-guide.md`, `docs/backup-restore/*`, and `docs/operations/runbooks/`.
