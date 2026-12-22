# 💻 Local Deployment Guide (Kind — \$0 AWS Spend)

Run the entire **AIOpsPilot** platform locally on macOS (16 GB RAM) or Windows (WSL2) using **Kind** and **Nginx Ingress** with zero AWS spend.

---

## 🔧 What You Need to Update (Reusability Checklist)

Anyone cloning this repository only needs to customize **one config file** and pass **runtime secrets outside Git**:

| Item | Where to Update | Required? | Notes |
| :--- | :--- | :---: | :--- |
| **Domain, GitHub Owner/Repo, Topic, Email & Secrets** | `cp .env.example .env` *(gitignored)* | **Yes** | One file for both Local Kind and AWS EKS. Run `./scripts/apply-config.sh` after editing to sync all manifests automatically. |
| **Local DNS Entries** | `/etc/hosts` *(or Windows `hosts`)* | **Yes** | Maps the 5 `*-local.<DOMAIN_NAME>` hostnames to `127.0.0.1`. |
| **GitHub PAT (`GH_PAT`)** | K8s Secret (`jenkins-github-credentials`) | **Optional** | Needed only if you want Jenkins GitHub Organization Scan to discover your repos (`topic: aiopspilot`). |
| **OpenAI API Key (`OPENAI_API_KEY`)** | K8s Secret (`portal-openai-secret`) | **Optional** | Enables the LangGraph + 16-tool MCP AI Ops chat assistant in the Portal. |
| **Slack Webhook (`SLACK_WEBHOOK_URL`)** | K8s Secret (`alertmanager-slack-secret`) | **Optional** | Routes Prometheus Alertmanager SRE alerts to your Slack `#alerts` channel. |

---

## 1. Install Prerequisites (macOS & Windows)

- **macOS (Homebrew)**:
  ```bash
  ./scripts/setup-tools-macos.sh
  ```
- **Windows (PowerShell as Administrator)** *(use WSL2 Ubuntu for bash/Ansible scripts)*:
  ```powershell
  .\scripts\setup-tools-windows.ps1 -ConfigureHosts
  ```
- Cap **Docker Desktop → Settings → Resources** to **4 CPUs / 6 GB RAM** so your laptop stays responsive.

| Tool | Target / Minimum | Purpose |
| :--- | :--- | :--- |
| **Docker Desktop** | Latest (`4 CPU / 6 GB RAM`) | Container runtime for Kind |
| **Kind / kubectl / Helm** | `0.33+` / `1.35+` / `4.0+` | Local K8s cluster (`v1.36.4`) & Helm deployments |
| **Terraform / TFLint / Checkov** | `1.14.3` / `0.66+` / `3.4.15` | Static IaC & security validation |
| **Gitleaks / Ansible** | `8.x` / `ansible-core 2.16+` | Secret scanning & Day-2 backup/restore |

---

## 2. Clone & Customize for Your Domain (Single File)

```bash
git clone https://github.com/venkatesh-singamsetty/aiops-pilot.git
cd aiops-pilot
```

Copy [`.env.example`](../.env.example) to gitignored `.env` and update Section 1 (and optional Section 2 secrets — see [**Credentials & Secrets Setup Guide**](credentials_setup.md) for direct URLs & steps to create `GH_PAT`, `OPENAI_API_KEY`, `BACKUP_PASSPHRASE`, and `SLACK_WEBHOOK_URL`):
```bash
cp .env.example .env
# Edit .env with your DOMAIN_NAME, GITHUB_OWNER, AWS_REGION, and optional secrets:
# DOMAIN_NAME="yourdomain.com"
# GITHUB_OWNER="your-github-username"
# GITHUB_REPO="aiops-pilot"
# GITHUB_TOPIC="aiopspilot"
# ADMIN_EMAIL="devops@yourdomain.com"
# AWS_REGION="us-east-1"
```

Sync all Ingress rules, Jenkins overlays, Argo CD apps, Ansible inventories, and Portal config in one command:
```bash
./scripts/apply-config.sh

# Enable local Gitleaks pre-commit & pre-push hooks (blocks accidental secret commits/pushes)
git config core.hooksPath .githooks
```

---

## 3. Configure `/etc/hosts`

Add the 5 lines printed by `./scripts/apply-config.sh` (replace `example.com` with your `DOMAIN_NAME`):
```bash
cat <<'EOF' | sudo tee -a /etc/hosts
# 🚀 AIOpsPilot (Local Kind)
127.0.0.1 jenkins-local.example.com
127.0.0.1 argocd-local.example.com
127.0.0.1 grafana-local.example.com
127.0.0.1 prometheus-local.example.com
127.0.0.1 aiops-local.example.com
EOF
```

---

## 4. Deploy Locally (Selective Profiles)

### Profile 1 — Core (Kind + Nginx Ingress + Jenkins CasC + Argo CD)
```bash
# 1. Create Kind cluster, Ingress-Nginx, namespaces, RBAC, and Jenkins Controller
./scripts/local-up.sh

# 2. (Optional) Configure GitHub PAT for automatic repo discovery (topic: aiopspilot)
kubectl -n jenkins-system create secret generic jenkins-github-credentials \
  --from-literal=username="$GITHUB_OWNER" \
  --from-literal=password="$GH_PAT" \
  --dry-run=client -o yaml | kubectl apply -f -

# 3. Install Argo CD (lightweight local values)
helm repo add argo https://argoproj.github.io/argo-helm && helm repo update argo
helm upgrade --install argocd argo/argo-cd \
  --namespace argocd --version 10.20.12 \
  -f kubernetes/argocd/install/values-local.yaml --wait --timeout 5m

# 4. Register Jenkins & Observability as GitOps-managed Argo CD Applications
kubectl apply -f kubernetes/argocd/applications/jenkins-local.yaml
kubectl apply -f kubernetes/argocd/applications/observability-local.yaml
```

### Profile 2 — Metrics, SRE Alerts & Grafana (Prometheus + Alertmanager + Grafana)
```bash
# (Optional) Create Slack webhook secret for Alertmanager (zero secrets in Git)
kubectl -n observability create secret generic alertmanager-slack-secret \
  --from-literal=webhook_url="$SLACK_WEBHOOK_URL" \
  --dry-run=client -o yaml | kubectl apply -f -

# Install Prometheus, Alertmanager, and Grafana
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts && helm repo update prometheus-community
helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace observability --version 96.9.1 \
  -f kubernetes/observability/prometheus/values-local.yaml --wait --timeout 5m

# Apply custom Jenkins Grafana dashboard + 6 SRE PrometheusRule alerts
kubectl apply -f kubernetes/observability/grafana/jenkins-dashboard-cm.yaml
kubectl apply -f kubernetes/observability/prometheus/alerts.yaml
```

### Profile 3 — Logs & Real Build Traces (Loki + Tempo + Grafana Alloy)
```bash
helm repo add grafana https://grafana.github.io/helm-charts && helm repo update grafana
helm upgrade --install loki grafana/loki --namespace observability --version 6.24.0 -f kubernetes/observability/loki/values-local.yaml --wait --timeout 3m
helm upgrade --install tempo grafana/tempo --namespace observability --version 1.16.0 -f kubernetes/observability/tempo/values-local.yaml --wait --timeout 3m
helm upgrade --install alloy grafana/alloy --namespace observability --version 0.11.0 -f kubernetes/observability/alloy/values-local.yaml --wait --timeout 3m
```

### Profile 4 — AIOpsPilot Portal (Dashboard + LangGraph + 16 Read-Only MCP Tools)
```bash
# Build & load Portal image into Kind
docker build -t aiops-pilot-portal:local ./portal
kind load docker-image aiops-pilot-portal:local --name aiopspilot-local

# Create OpenAI API key secret (outside Git)
kubectl -n jenkins-system create secret generic portal-openai-secret \
  --from-literal=OPENAI_API_KEY="$OPENAI_API_KEY" \
  --dry-run=client -o yaml | kubectl apply -f -

# Deploy Portal RBAC, Deployment, Service, and local Ingress
kubectl apply -f kubernetes/portal/rbac.yaml
kubectl apply -f kubernetes/portal/deployment.yaml
kubectl apply -f kubernetes/portal/service.yaml
kubectl apply -f kubernetes/ingress/local-ingress.yaml
```

---

## 5. Access URLs & Retrieve Local Passwords

> **Security**: Zero passwords are stored in Git. All credentials are generated at runtime into Kubernetes Secrets.

| Service | Local URL | Username | Password Command |
| :--- | :--- | :--- | :--- |
| **AIOpsPilot Portal** | `http://aiops-local.<DOMAIN_NAME>` | *(none locally)* | Live dashboard + 16 read-only MCP/LangGraph tools |
| **Jenkins** | `http://jenkins-local.<DOMAIN_NAME>` | `admin` | `kubectl -n jenkins-system get secret jenkins-admin-credentials -o jsonpath='{.data.jenkins-admin-password}' \| base64 -d; echo` |
| **Argo CD** | `http://argocd-local.<DOMAIN_NAME>` | `admin` | `kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' \| base64 -d; echo` |
| **Grafana** | `http://grafana-local.<DOMAIN_NAME>` | `admin` | `kubectl -n observability get secret kube-prometheus-stack-grafana -o jsonpath='{.data.admin-password}' \| base64 -d; echo` |
| **Prometheus** | `http://prometheus-local.<DOMAIN_NAME>` | *(none locally)* | Open UI directly (targets, PromQL, 6 SRE alert rules) |

---

## 6. Verify, Backup/Restore & Teardown

```bash
# Run full static & security checks (Gitleaks, Terraform, Checkov, Helm, Ansible)
./scripts/validate-local.sh

# Stateless build-history-only AES-256 backup & restore (Ansible)
export BACKUP_PASSPHRASE="ChangeMe-StrongPassphrase-12+"
./scripts/backup.sh
./scripts/restore.sh

# Clean local teardown (reclaims 100% Mac/WSL RAM)
./scripts/local-down.sh
```
