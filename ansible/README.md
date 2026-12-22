# Ansible — Stateless Jenkins DR, Verification & Pre-Destroy Automation

Ansible playbooks and roles for encrypted build-history-only Jenkins backups, restores, platform health verification, and pre-destroy safety checks across Local Kind and AWS EKS.

## Layout

| Path | Purpose |
| :--- | :--- |
| `ansible.cfg` | Local Ansible configuration (roles path, stdout callback) |
| `inventory/local/hosts.ini` | Local Kind inventory (`http://jenkins-local.<DOMAIN_NAME>`) |
| `inventory/aws/{dev,prod}.ini` | AWS EKS inventories (`https://jenkins[-dev].<DOMAIN_NAME>`) |
| `playbooks/jenkins-backup.yml` | Quiet-down Jenkins → archive `builds/` + `nextBuildNumber` + encryption keys → AES-256-CBC + SHA-256 |
| `playbooks/jenkins-restore.yml` | Verify SHA-256 → decrypt AES-256 archive → restore build history into Jenkins PVC |
| `playbooks/verify.yml` | Smoke-test Jenkins, Argo CD, Grafana, Prometheus, and Portal endpoints |
| `playbooks/pre-destroy.yml` | Safety backup + orphan resource verification before tearing down EKS |
| `roles/*` | Modular roles (`jenkins_backup`, `jenkins_restore`, `platform_verify`, `pre_destroy_check`), each with `defaults/main.yml` |

## Variables & Secrets

- Inventory URLs and `aws_region` are synced from [`../aiopspilot.env`](../aiopspilot.env) via `./scripts/apply-config.sh`.
- Each role defines defaults in `roles/<role>/defaults/main.yml`.
- `BACKUP_PASSPHRASE` (min 12 chars) is read strictly from the environment (`lookup('env', 'BACKUP_PASSPHRASE')`) and never stored in Git.

## Running Backups & Restores

### Option 1 — GitHub Actions (Recommended for AWS EKS)
[`.github/workflows/jenkins-dr.yml`](../.github/workflows/jenkins-dr.yml) runs these exact Ansible playbooks via keyless OIDC:
- **Scheduled Backup**: Automatically runs daily at **`2:00 AM CST` (`08:00 UTC`)** against `prod` → `s3://aiopspilot-prod-backups-<ACCOUNT_ID>/jenkins-history/` (exits cleanly if EKS is torn down).
- **Manual Backup / Restore**: Open **GitHub → Actions → `Jenkins Backup & Restore (DR)`**, choose `environment` (`dev` / `prod`), `action` (`backup` / `restore`), and optional `backup_file` (blank = latest S3 archive).

### Option 2 — Local CLI (Kind or AWS EKS)
```bash
# Automatically loads BACKUP_PASSPHRASE from gitignored .env
./scripts/backup.sh    # Runs playbooks/jenkins-backup.yml
./scripts/restore.sh   # Runs playbooks/jenkins-restore.yml
```

Full guide: [`docs/backup_and_dr.md`](../docs/backup_and_dr.md)
