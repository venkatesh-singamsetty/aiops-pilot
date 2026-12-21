# ☁️ AWS EKS Deployment Guide (Dev & Prod — Keyless OIDC + Local CLI)

Deploy **AIOpsPilot** to **AWS EKS `1.31` (Graviton `t4g` Spot)** with **1 Shared ALB**, **free wildcard ACM TLS**, **Route 53 DNS**, **EKS Pod Identity**, and **\$10 AWS Budget guardrails** — estimated at **~\$1.60 / 8-hour demo** (both `dev` and `prod` use low-cost learning defaults; see [production_recommendations.md](production_recommendations.md) for enterprise HA upgrades).

> **Deployment Policy**: Nothing deploys to AWS automatically on push. Both `dev` and `prod` are strictly **manual-trigger** (`workflow_dispatch` or local CLI):
> - **`dev`**: Deployable from **any branch** (`develop` or feature branches) → `https://{aiops,jenkins,argocd,grafana,prometheus}-dev.<DOMAIN_NAME>`
> - **`prod`**: Locked to **`main` branch only** (after PR review + 4 required CI checks) → `https://{aiops,jenkins,argocd,grafana,prometheus}.<DOMAIN_NAME>` and automatically cuts a SemVer Git tag (`v1.0.0+`).

---

## 🔧 What You Need to Update (Reusability Checklist)

Anyone cloning this repository to deploy in their own AWS account must update these exact items:

| # | Item | Where to Update | Required? | Notes |
| :---: | :--- | :--- | :---: | :--- |
| 1 | **Domain, GitHub Owner/Repo, Region** | [`jenkinspilot.env`](../jenkinspilot.env) + `./scripts/apply-config.sh` | **Yes** | Syncs domain, GitHub org/repo, and AWS region across Terraform, Ingress, Argo CD, and Ansible. |
| 2 | **Route 53 Hosted Zone** | AWS Route 53 *(or set `create_route53_zone = true`)* | **Yes** | Reuses your existing public hosted zone for `<DOMAIN_NAME>` by default; set `create_route53_zone = true` to let Terraform create one. |
| 3 | **AWS OIDC Role + S3 State Bucket** | Run `./scripts/bootstrap-oidc.sh` *(one-time)* | **Yes (for CI)** | Creates the remote Terraform state S3 bucket (`TF_STATE_BUCKET`) and keyless GitHub OIDC IAM role (`AWS_OIDC_ROLE_ARN`). Zero long-lived AWS keys! |
| 4 | **GitHub Environments & Branch Protection** | Run `./scripts/setup-github-envs.sh` *(one-time)* | **Yes (for CI)** | Configures `dev` (any branch) and `prod` (`main`-only) environments plus `main` branch protection. |
| 5 | **GitHub Repository Variables** | Settings → Secrets & Variables → **Variables** | **Yes (for CI)** | `DOMAIN_NAME`, `AWS_REGION`, `TF_STATE_BUCKET`, `ADMIN_IP_CIDR` *(optional static IP/32 for EKS API access)*. |
| 6 | **GitHub Repository Secrets** | Settings → Secrets & Variables → **Secrets** | **Yes** | `AWS_OIDC_ROLE_ARN` *(required for CI)*, `OPENAI_API_KEY` *(Portal AI chat)*, `GH_PAT` *(Jenkins Org Scan)*, `SLACK_WEBHOOK_URL` *(Alertmanager `#alerts`)*, `BUDGET_ALERT_EMAIL` *(AWS \$10 budget email)*. |

---

## 1. Prerequisites

- AWS CLI v2 authenticated to your target AWS account (`aws sts get-caller-identity`).
- GitHub CLI (`gh auth status`) authenticated to your forked/cloned repository.
- Terraform `1.9.8+`, `kubectl 1.31+`, `helm 3.17+`.
- A domain you control in Route 53 (e.g. `yourdomain.com`).

---

## 2. One-Time AWS & GitHub Bootstrap

### Step 2.1 — Customize Config
Edit [`jenkinspilot.env`](../jenkinspilot.env) with your `DOMAIN_NAME`, `GITHUB_OWNER`, `GITHUB_REPO`, `ADMIN_EMAIL`, and `AWS_REGION`, then run:
```bash
./scripts/apply-config.sh
```

### Step 2.2 — Bootstrap Remote State S3 Bucket & Keyless OIDC Role
```bash
./scripts/bootstrap-oidc.sh
```
This script creates:
1. Encrypted, versioned S3 bucket for Terraform remote state (native S3 lockfile — `$0` DynamoDB cost).
2. GitHub OIDC Identity Provider (`token.actions.githubusercontent.com`) + least-privilege IAM Role scoped strictly to your `GITHUB_OWNER/GITHUB_REPO`.
3. Prints the exact `AWS_OIDC_ROLE_ARN` and `TF_STATE_BUCKET` values to save in GitHub Secrets/Variables.

### Step 2.3 — Configure GitHub Environments (`dev` & `prod`) & Secrets
```bash
./scripts/setup-github-envs.sh

# Set required GitHub Secrets & Variables (replace with your values)
gh secret set AWS_OIDC_ROLE_ARN --body "arn:aws:iam::<ACCOUNT_ID>:role/aiops-pilot-github-oidc"
gh secret set OPENAI_API_KEY    --body "sk-..."
gh secret set GH_PAT            --body "ghp_..."
gh secret set SLACK_WEBHOOK_URL --body "https://hooks.slack.com/services/..."
gh secret set BUDGET_ALERT_EMAIL --body "you@yourdomain.com"

gh variable set DOMAIN_NAME     --body "yourdomain.com"
gh variable set AWS_REGION      --body "us-east-1"
gh variable set TF_STATE_BUCKET --body "<bucket-from-step-2.2>"
```

---

## 3. Deploy to AWS EKS

You can deploy via **GitHub Actions (Recommended)** or **Local CLI** — both share the exact same Terraform remote state and Kubernetes bootstrap scripts.

### Option A — Deploy via GitHub Actions (Keyless OIDC)
1. Open **GitHub → Actions → `Deploy / Destroy AWS EKS Platform (Manual OIDC)`** ([`.github/workflows/deploy-aws.yml`](../.github/workflows/deploy-aws.yml)).
2. Click **Run workflow** and select:
   - **Branch**: `develop` (for `dev`) or `main` (for `prod` after PR review & merge).
   - **Environment**: `dev` or `prod`.
   - **Action**:
     - `plan` — dry-run Terraform plan (safe, zero changes).
     - `deploy` — provisions VPC + EKS `1.31` + ACM wildcard TLS + bootstraps ALB Controller, Argo CD, Jenkins, MELT Observability, Alertmanager Slack, and AIOpsPilot Portal (pulls multi-arch GHCR image).
     - `rollback` — restores `previous` or a specific `vX.Y.Z` Git tag.
     - `destroy` — clean teardown to **\$0 AWS spend**.
3. On a successful `prod` deploy from `main`, the workflow automatically cuts the next SemVer release tag (`v1.0.0`, `v1.0.1`, ...).

### Option B — Deploy via Local CLI
```bash
# Export runtime secrets (never committed to Git)
export OPENAI_API_KEY="sk-..."
export GH_PAT="ghp_..."
export SLACK_WEBHOOK_URL="https://hooks.slack.com/services/..."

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
aws eks update-kubeconfig --region us-east-1 --name jenkinspilot-dev-eks   # or jenkinspilot-prod-eks
kubectl get pods -A
kubectl get ingress -A
```

---

## 5. Day-2 Upgrades, Rollbacks & Force-Unlock

- **Banking-Grade Per-Environment Upgrades**:
  1. Bump the pinned chart/image version in `kubernetes/argocd/applications/{jenkins,observability}-dev.yaml` or `kubernetes/jenkins/controllers/controller-main/values-dev.yaml` on `develop`.
  2. Validate in `dev`, then promote the exact version pin to `*-prod.yaml` via PR to `main`.
- **1-Click Rollback**: Run **`Deploy / Destroy AWS EKS Platform`** with `action: rollback` and `target_ref: previous` (or any `vX.Y.Z` tag).
- **Stuck Terraform State Lock**: Run **`Terraform Force Unlock (Emergency)`** ([`.github/workflows/terraform-unlock.yml`](../.github/workflows/terraform-unlock.yml)) with `environment` (`dev`/`prod`) and the `lock_id` from the error output.

---

## 6. Clean AWS Teardown (Return to \$0 Spend)

Always destroy the cluster when finished with your demo session:
- **Via GitHub Actions**: Run `Deploy / Destroy AWS EKS Platform` with `environment: dev` (or `prod`) and `action: destroy`.
- **Via Local CLI**:
  ```bash
  ./scripts/destroy-aws.sh dev   # or prod
  ```
The teardown script deletes Ingresses/ALBs and PVCs *before* running `terraform destroy` so no orphaned ENIs, Load Balancers, or EBS volumes remain.
