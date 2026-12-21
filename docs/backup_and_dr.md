# Stateless Backup, Restore & Disaster Recovery (Ansible)

> **Status**: Live local DR drill **passed on Kind**.

## 1. Stateless Design Philosophy
Jenkins config, plugins, agents, and jobs (CasC + GitHub topic Org Scan) live in Git and rebuild from scratch. Workspaces and build artifacts are **excluded** (artifacts belong in external object/package storage, never on Jenkins PVC).

Backups archive **only** what Git cannot recreate:
1. `jobs/**/builds/` (build history, parameters, pipeline views — excluding `archive/` and `workspace*`)
2. `jobs/**/nextBuildNumber` (preserves monotonic build numbers)
3. `secret.key`, `secret.key.not-so-secret`, `secrets/master.key`, `secrets/hudson.util.Secret`

## 2. Playbooks & Commands (`ansible/playbooks/`)
- **Backup** (`backup.yml` -> `./scripts/backup.sh`): `POST /quietDown` (UI stays online; active agents drain) -> lean `tar.gz` -> OpenSSL `aes-256-cbc -pbkdf2` (`BACKUP_PASSPHRASE` env var outside Git) -> SHA256 verify -> local `./backups/` or AWS S3 (`--sse AES256`) -> always `POST /cancelQuietDown`.
- **Restore** (`restore.yml` -> `./scripts/restore.sh`): Download from S3/local -> verify SHA256 -> decrypt & extract into `/var/jenkins_home` -> restart pod -> verify `HTTP 200`.
- **Verify & Pre-Destroy** (`verify.yml`, `pre-destroy.yml` -> `./scripts/pre-destroy-check.sh`): Health check & pre-teardown safety checks.

```bash
export BACKUP_PASSPHRASE="ChangeMe-StrongPassphrase-12+"
./scripts/backup.sh    # Add BACKUP_TARGET=s3 BACKUP_S3_BUCKET=<bucket> for AWS
./scripts/restore.sh
```

## 3. Observed Live DR Drill Proof
- Encrypted archive size: **38 KB** (`SHA256: OK`, `ok=13, failed=0`).
- Simulated loss by deleting `/var/jenkins_home/jobs/jenkinspilot-samples/jobs/python-app/builds/`.
- `./scripts/restore.sh` restored archive cleanly (`ok=9, failed=0`, `/login HTTP 200`) and Jenkins API confirmed Build `#2` (`result: "SUCCESS"`, `duration: 9141`).
