# Skill: Backup & Restore Validation

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Guarantee application-consistent, encrypted Jenkins backups and proven recovery into a brand-new persistent volume.
- **Scope**: `ansible/roles/jenkins_backup/`, `ansible/roles/jenkins_restore/`, `scripts/backup.sh`, `scripts/restore.sh`.
- **Inputs**: Running Jenkins controller, encryption key/passphrase (external), local backup directory or AWS S3 bucket.
- **Expected Outputs**: Verified encrypted backup archive + SHA256 checksum, plus a successful restore drill into a fresh PVC.
- **Rules**:
  - Always perform Jenkins quiet-down and wait for active builds to finish before archiving.
  - Preserve Jenkins encryption keys (`secret.key`, `secret.key.not-so-secret`, `secrets/master.key`, `secrets/hudson.util.Secret`) inside the encrypted backup—never in plaintext Git.
  - Never rely on EBS snapshots as the primary backup strategy.
- **Validation Steps**:
  1. Run backup playbook; verify archive exists, is encrypted, and matches SHA256 checksum.
  2. Delete/replace Jenkins PVC with a fresh empty PVC.
  3. Run restore playbook; verify Jenkins boots, existing jobs/credentials work, and new builds succeed.
- **Documentation Responsibilities**: Update `docs/backup-restore/*` with observed timings and verification outputs.
