# Stateless Backup, Restore & Disaster Recovery (Ansible)

> **Status**: Live local DR drill **passed on Kind**.

```mermaid
flowchart LR
  CRON["Daily 2:00 AM CST (jenkins-dr.yml)"] --> CHK{"EKS Active?"}
  CHK -- "No ($0 torn down)" --> SKIP["Exit 0 Cleanly"]
  CHK -- "Yes" --> CIDR["Temp Allowlist Runner /32"]
  CIDR --> QD["Jenkins /quietDown"]
  QD --> TAR["Archive builds/ + nextBuildNumber + keys"]
  TAR --> ENC["OpenSSL AES-256-CBC + SHA-256"]
  ENC --> S3["Upload to S3 (SSE-S3 AES256)"]
  S3 --> UNQD["Jenkins /cancelQuietDown + Revoke /32"]

  MAN["Manual workflow_dispatch (Restore)"] --> DL["Download S3 Archive + Verify SHA-256"]
  DL --> DEC["Decrypt -> Extract to Jenkins PVC"]
  DEC --> RST["Restart Jenkins Pod -> Verify HTTP 200"]
```

## 1. Stateless Design Philosophy
Jenkins config, plugins, agents, and jobs (CasC + GitHub topic Org Scan) live in Git and rebuild from scratch. Workspaces and build artifacts are **excluded** (artifacts belong in external object/package storage, never on Jenkins PVC).

Backups archive **only** what Git cannot recreate:
1. `jobs/**/builds/` (build history, parameters, pipeline views — excluding `archive/` and `workspace*`)
2. `jobs/**/nextBuildNumber` (preserves monotonic build numbers)
3. `secret.key`, `secret.key.not-so-secret`, `secrets/master.key`, `secrets/hudson.util.Secret`

## 2. Playbooks & Commands (`ansible/playbooks/`)
- **Jenkins Backup** (`jenkins-backup.yml` -> `./scripts/backup.sh`): `POST /quietDown` (UI stays online; active agents drain) -> lean `tar.gz` -> OpenSSL `aes-256-cbc -pbkdf2` (`BACKUP_PASSPHRASE` env var outside Git) -> SHA256 verify -> local `./backups/` or AWS S3 (`--sse AES256`) -> always `POST /cancelQuietDown`.
- **Jenkins Restore** (`jenkins-restore.yml` -> `./scripts/restore.sh`): Download from S3/local -> verify SHA256 -> decrypt & extract into `/var/jenkins_home` -> restart pod -> verify `HTTP 200`.
- **Verify & Pre-Destroy** (`verify.yml`, `pre-destroy.yml` -> `./scripts/pre-destroy-check.sh`): Health check & pre-teardown safety checks.

```bash
export BACKUP_PASSPHRASE="ChangeMe-StrongPassphrase-12+"
./scripts/backup.sh    # Add BACKUP_TARGET=s3 BACKUP_S3_BUCKET=<bucket> for AWS
./scripts/restore.sh
```

## 3. Automated Schedule & Manual Restore (GitHub Actions)
[`.github/workflows/jenkins-dr.yml`](../.github/workflows/jenkins-dr.yml) automates DR on AWS EKS using keyless OIDC and your `BACKUP_PASSPHRASE` GitHub Secret:
- **Scheduled Backup**: Runs daily at **`2:00 AM CST` (`08:00 UTC`)** against `prod` (`s3://aiopspilot-prod-backups-<ACCOUNT_ID>/jenkins-history/`). If the EKS cluster is torn down (\$0 spend), it exits cleanly without failing.
- **Manual Backup / Restore (`workflow_dispatch`)**: Open **GitHub → Actions → `Jenkins Backup & Restore (DR)`**, select `environment` (`dev` or `prod` — `prod` locked to `main`), `action` (`backup` or `restore`), and optional `backup_file` (leave blank to restore the latest S3 archive).
- **Zero-Exposure EKS Access**: Temporarily allowlists the GitHub runner `/32` IP on the EKS API for the duration of the play and revokes it in an `if: always()` cleanup step.

## 4. Observed Live DR Drill Proof
- Encrypted archive size: **38 KB** (`SHA256: OK`, `ok=13, failed=0`).
- Simulated loss by deleting `/var/jenkins_home/jobs/aiopspilot-samples/jobs/python-app/builds/`.
- `./scripts/restore.sh` restored archive cleanly (`ok=9, failed=0`, `/login HTTP 200`) and Jenkins API confirmed Build `#2` (`result: "SUCCESS"`, `duration: 9141`).
