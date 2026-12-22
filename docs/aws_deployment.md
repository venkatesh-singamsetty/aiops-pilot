# ☁️ AWS EKS Deployment Guide (Dev & Prod — Keyless OIDC + Local CLI)

Deploy **AIOpsPilot** to **AWS EKS `1.36` (Graviton `t4g` Spot)** with **1 Shared ALB**, **free wildcard ACM TLS**, **Route 53 DNS**, **EKS Pod Identity**, and **\$10 AWS Budget guardrails** — estimated at **~\$1.60 / 8-hour demo** (both `dev` and `prod` use low-cost learning defaults; see [production_recommendations.md](production_recommendations.md) for enterprise HA upgrades).

> **Deployment Policy**: Nothing deploys to AWS automatically on push. Both `dev` and `prod` are strictly **manual-trigger** (`workflow_dispatch` or local CLI):
> - **`dev`**: Deployable from **any branch** (`develop` or feature branches) → `https://{aiops,jenkins,argocd,grafana,prometheus}-dev.<DOMAIN_NAME>`
> - **`prod`**: Locked to **`main` branch only** (after PR review + 4 required CI checks) → `https://{aiops,jenkins,argocd,grafana,prometheus}.<DOMAIN_NAME>` and automatically cuts a SemVer Git tag (`v1.0.0+`).

---

## 🔧 What You Need to Update (Reusability Checklist)

Anyone cloning this repository to deploy in their own AWS account must update these exact items:

| # | Item | Where to Update | Required? | Notes |
| :---: | :--- | :--- | :---: | :--- |
| 1 | **Single Config & Secrets File (`.env`)** | `cp .env.example .env` *(gitignored)* + `./scripts/apply-config.sh` | **Yes** | One file for both non-secret config (`DOMAIN_NAME`, `GITHUB_OWNER`, `AWS_REGION`, `TF_STATE_BUCKET`, `ADMIN_IP_CIDR`) and secrets (`GH_PAT`, `OPENAI_API_KEY`, `BACKUP_PASSPHRASE`, `SLACK_WEBHOOK_URL`, `BUDGET_ALERT_EMAIL`). |
| 2 | **Route 53 Hosted Zone** | AWS Route 53 *(or set `create_route53_zone = true`)* | **Yes** | Reuses your existing public hosted zone for `<DOMAIN_NAME>` by default; set `create_route53_zone = true` to let Terraform create one. |
| 3 | **GitHub Environments, Vars & Secrets** | Run `./scripts/setup-github-envs.sh` *(one-time)* | **Yes (for CI)** | Creates `dev` (any branch) and `prod` (`main`-only) environments, `main` branch protection, and pushes Section 1 → GitHub Variables & Section 2 → GitHub Secrets. |
| 4 | **Terraform Remote State Bucket** | `terraform/bootstrap` → `TF_STATE_BUCKET` var | **Yes (for CI)** | Encrypted S3 bucket with native S3 lockfile (`use_lockfile = true`, \$0 DynamoDB). |
| 5 | **Keyless AWS OIDC Role (`AWS_ROLE_ARN`)** | Run `./scripts/bootstrap-oidc.sh` *(one-time)* | **Yes (for CI)** | Creates the GitHub OIDC IAM role scoped strictly to your repo and saves `AWS_ROLE_ARN` as a GitHub Repository Variable. Zero long-lived AWS keys! |

---

## 1. Prerequisites

- AWS CLI v2 authenticated to your target AWS account (`aws sts get-caller-identity`).
- GitHub CLI (`gh auth status`) authenticated to your forked/cloned repository.
- Terraform `1.14+` (`>= 1.10`), `kubectl 1.35+`, `helm 4.0+`.
- A domain you control in Route 53 (e.g. `yourdomain.com`).

---

## 2. One-Time AWS & GitHub Bootstrap (Follow in Order)

### Step 2.1 — Fork, Clone & Verify CLI Auth
Fork this repository to your own GitHub account, then clone your fork and verify both CLIs are authenticated:
```bash
git clone https://github.com/<YOUR_GITHUB_USER>/aiops-pilot.git
cd aiops-pilot

gh auth status                     # must be logged into your GitHub account (run `gh auth login` if not)
aws sts get-caller-identity        # must return your target AWS Account ID
```

### Step 2.2 — Update One File (`.env`) & Sync Manifests
Copy [`.env.example`](../.env.example) to gitignored `.env`, fill in Section 1 (your `DOMAIN_NAME`, `GITHUB_OWNER`, `AWS_REGION`) and Section 2 (your secrets), then sync all static manifests:
```bash
cp .env.example .env
# Edit .env (gitignored — NEVER committed)
./scripts/apply-config.sh
```

### Step 2.3 — Push Variables & Secrets to GitHub Actions (Zero AWS Resources)
Run one command to configure GitHub Environments (`dev`/`prod`), `main` branch protection, Repository Variables (Section 1 of `.env`), and Repository Secrets (Section 2 of `.env`):
```bash
./scripts/setup-github-envs.sh
```
Verify everything was synced to GitHub Actions:
```bash
gh variable list
gh secret list
```
You should see:
- **Repository Variables**: `DOMAIN_NAME`, `AWS_REGION`, `TF_STATE_BUCKET`, *(optional)* `ADMIN_IP_CIDR`
- **Repository Secrets**: `GH_PAT`, `OPENAI_API_KEY`, `BACKUP_PASSPHRASE`, `SLACK_WEBHOOK_URL`, `BUDGET_ALERT_EMAIL` *(any non-empty keys from `.env`)*
- **GitHub Environments**: `dev` (any branch) and `prod` (`main` branch only) with `ENV_NAME` and `JENKINS_HOSTNAME` set

### Step 2.4 — Create Terraform Remote State S3 Bucket (One-Time)
Create the encrypted S3 bucket (`aiopspilot-tf-state-<AWS_ACCOUNT_ID>`, matching `TF_STATE_BUCKET` set in Step 2.3):
```bash
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
(
  cd terraform/bootstrap
  terraform init
  terraform apply -var="state_bucket_name=aiopspilot-tf-state-${ACCOUNT_ID}"
)
```

### Step 2.5 — Bootstrap Keyless AWS IAM OIDC Role (`AWS_ROLE_ARN`)
Run this **only when you are ready to enable AWS deployments**:
```bash
./scripts/bootstrap-oidc.sh
```
This script:
1. Reuses or creates the AWS IAM OIDC Identity Provider (`token.actions.githubusercontent.com`).
2. Creates IAM role `aiopspilot-github-actions-role` scoped strictly to your `GITHUB_OWNER/GITHUB_REPO` (`main` branch + `dev`/`prod` environments).
3. Saves `AWS_ROLE_ARN` directly to GitHub Repository Variables via `gh variable set` — zero static AWS access keys!

---

## 3. Deploy to AWS EKS

You can deploy via **GitHub Actions (Recommended)** or **Local CLI** — both share the exact same Terraform remote state and Kubernetes bootstrap scripts.

### Option A — Deploy via GitHub Actions (Keyless OIDC)
1. Open **GitHub → Actions → `Deploy AWS EKS (OIDC)`** ([`.github/workflows/deploy-aws.yml`](../.github/workflows/deploy-aws.yml)).
2. Click **Run workflow** and select:
   - **Branch**: `develop` (for `dev`) or `main` (for `prod` after PR review & merge).
   - **Environment**: `dev` or `prod`.
   - **Action**:
     - `plan` — dry-run Terraform plan (safe, zero changes — recommended first run).
     - `deploy` — provisions VPC + EKS `1.36` + ACM wildcard TLS + bootstraps ALB Controller, Argo CD, Jenkins, MELT Observability, Alertmanager Slack, and AIOpsPilot Portal (pulls multi-arch GHCR image).
     - `rollback` — restores `previous` or a specific `vX.Y.Z` Git tag.
     - `destroy` — clean teardown to **\$0 AWS spend**.
3. On a successful `prod` deploy from `main`, the workflow automatically cuts the next SemVer release tag (`v1.0.0`, `v1.0.1`, ...).

### Option B — Deploy via Local CLI
```bash
# Load runtime secrets from gitignored .env
set -a && source .env && set +a

# Deploy Dev (~15 mins)
./scripts/deploy-aws.sh dev

# Or Deploy Prod (~15 mins)
./scripts/deploy-aws.sh prod
```

---

## 4. Access All 5 HTTPS URLs & Retrieve Credentials

All 5 services share **1 AWS Application Load Balancer** with a **free wildcard ACM TLS certificate** (`*.<DOMAIN_NAME>`):

| Service | AWS Dev URL | AWS Prod URL | Username | Password Command |
| :--- | :--- | :--- | :--- | :--- |
| **AIOpsPilot Portal** | `https://aiops-dev.<DOMAIN_NAME>` | `https://aiops.<DOMAIN_NAME>` | *(read-only UI)* | Live dashboard + 16 MCP/LangGraph tools |
| **Jenkins** | `https://jenkins-dev.<DOMAIN_NAME>` | `https://jenkins.<DOMAIN_NAME>` | `admin` | `kubectl -n jenkins-system get secret jenkins-admin-credentials -o jsonpath='{.data.jenkins-admin-password}' \| base64 -d; echo` |
| **Argo CD** | `https://argocd-dev.<DOMAIN_NAME>` | `https://argocd.<DOMAIN_NAME>` | `admin` | `kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' \| base64 -d; echo` |
| **Grafana** | `https://grafana-dev.<DOMAIN_NAME>` | `https://grafana.<DOMAIN_NAME>` | `admin` | `kubectl -n observability get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' \| base64 -d; echo` |
| **Prometheus** | `https://prometheus-dev.<DOMAIN_NAME>` | `https://prometheus.<DOMAIN_NAME>` | *(cluster UI)* | Targets, PromQL, 6 SRE Alert Rules |

Update your local kubeconfig to inspect the cluster:
```bash
aws eks update-kubeconfig --region us-east-1 --name aiopspilot-dev-eks   # or aiopspilot-prod-eks
kubectl get pods -A
kubectl get ingress -A
```

---

## 5. Day-2 Upgrades, Rollbacks & Force-Unlock

- **Banking-Grade Per-Environment Upgrades**:
  1. Bump the pinned chart/image version in `kubernetes/argocd/applications/{jenkins,observability}-dev.yaml` or `kubernetes/jenkins/controllers/controller-main/values-dev.yaml` on `develop`.
  2. Validate in `dev`, then promote the exact version pin to `*-prod.yaml` via PR to `main`.
- **Automated Jenkins Backups & Manual DR Restore**: [`.github/workflows/jenkins-dr.yml`](../.github/workflows/jenkins-dr.yml) runs daily at `02:00 UTC` (skips cleanly if EKS is torn down) and supports manual **`Jenkins Backup & Restore (DR)`** runs (`action: backup` or `action: restore`, `environment: dev|prod`, optional `backup_file` — blank restores the latest S3 archive).
- **1-Click Rollback**: Run **`Deploy AWS EKS (OIDC)`** with `action: rollback` and `target_ref: previous` (or any `vX.Y.Z` tag).
- **Stuck Terraform State Lock**: Run **`Terraform Force Unlock (Emergency)`** ([`.github/workflows/terraform-unlock.yml`](../.github/workflows/terraform-unlock.yml)) with `environment` (`dev`/`prod`) and the `lock_id` from the error output.

---

## 6. Clean AWS Teardown (Return to \$0 Spend)

Always destroy the cluster when finished with your demo session:
- **Via GitHub Actions**: Run **`Deploy AWS EKS (OIDC)`** with `environment: dev` (or `prod`) and `action: destroy`.
- **Via Local CLI**:
  ```bash
  ./scripts/destroy-aws.sh dev   # or prod
  ```
The teardown script deletes Ingresses/ALBs and PVCs *before* running `terraform destroy` so no orphaned ENIs, Load Balancers, or EBS volumes remain.
