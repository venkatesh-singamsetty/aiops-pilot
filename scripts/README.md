# Scripts — Automation, Config Sync & Lifecycle Helpers

Portable helper scripts for local Kind clusters, AWS EKS bootstrapping, GitHub Environments/Secrets setup, validation, and DR. Every script automatically loads [`../aiopspilot.env`](../aiopspilot.env) and your single gitignored `.env` override.

## Script Reference

| Script | Purpose |
| :--- | :--- |
| `apply-config.sh` | Syncs `DOMAIN_NAME`, `GITHUB_OWNER`, `GITHUB_REPO`, `GITHUB_TOPIC`, `ADMIN_EMAIL`, and `AWS_REGION` from `aiopspilot.env` (+ `.local`) into all static manifests, inventories, and `.tfvars.example` files |
| `setup-github-envs.sh` | Configures GitHub `dev`/`prod` Environments, `main` branch protection, Repository Variables, and syncs Secrets from gitignored `.env` (or shell) to GitHub Actions |
| `bootstrap-oidc.sh` | One-time keyless AWS IAM OIDC role setup (`AWS_ROLE_ARN`) for GitHub Actions (zero static AWS keys) |
| `local-up.sh` / `local-down.sh` | Spin up or tear down the Local Kind cluster (`aiopspilot-local`) |
| `kctx.sh` | Switch `kubectl` between clusters: `./scripts/kctx.sh local\|dev\|prod\|status` (auto-fetches the EKS kubeconfig) |
| `deploy-aws.sh` / `destroy-aws.sh` | Provision or destroy AWS EKS via Terraform (only run with explicit approval) |
| `aws-bootstrap-k8s.sh` | Post-Terraform EKS bootstrap: StorageClass, AWS LB Controller, Argo CD, Jenkins, MELT, Portal, Shared ALB, and Route 53 records |
| `backup.sh` / `restore.sh` | Wrapper scripts for encrypted Ansible Jenkins backups and restores |
| `pre-destroy-check.sh` / `cost-check.sh` | Pre-teardown safety check and post-teardown AWS orphan resource check |
| `update-dashboard.sh` | Auto-updates the Live AWS Deployment Status table in `docs/dashboard.md` (CST) after `deploy`, `rollback`, or `destroy` |
| `validate-local.sh` | Local CI mirror: Gitleaks, Terraform `fmt`/`validate`, TFLint, Checkov, `kubeconform`, and Ansible `--syntax-check` |
| `setup-tools-macos.sh` / `setup-tools-windows.ps1` | Install required local CLI tools (`kind`, `kubectl`, `helm`, `terraform`, `ansible`, `gitleaks`, etc.) |
