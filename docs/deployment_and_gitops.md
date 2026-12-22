# Deployment & Argo CD GitOps Guide

```mermaid
flowchart LR
  DEVBR["develop branch (values-dev.yaml)"] --> DEVTEST["Manual deploy-aws.yml (dev)"]
  DEVTEST --> PR["PR to protected main"]
  PR --> CI["4 Required CI Gates (Gitleaks, TF/Checkov, Helm/kubeconform, Ansible)"]
  CI --> MAIN["main branch (values-prod.yaml)"]
  MAIN --> PROD["Manual deploy-aws.yml (prod)"]
  PROD --> TAG["Auto SemVer Tag (v1.0.0+) & Release"]
  PROD --> ARGO["Argo CD GitOps (Explicit Per-Env Pins)"]
```

## 1. Platform Tooling & Config Map

| Tool | Role | Key Config Files | What Is Enabled |
| :--- | :--- | :--- | :--- |
| **Kind** | Local single-node K8s cluster | [kubernetes/kind-config.yaml](../kubernetes/kind-config.yaml) | Host port `80`/`443` mapped to `ingress-nginx` + `8080`/`8443`/`3000` NodePorts |
| **Ingress (Nginx / AWS ALB)** | Zero-port domain routing | [local-ingress.yaml](../kubernetes/ingress/local-ingress.yaml), [aws-ingress.yaml](../kubernetes/ingress/aws-ingress.yaml) | All 5 URLs (`jenkins`, `argocd`, `grafana`, `prometheus`, `portal`); on AWS, `group.name: aiopspilot` shares **1 ALB** + free wildcard ACM TLS |
| **AI Ops Portal** | Live status dashboard + AI chatbot | [portal/](../portal/), [kubernetes/portal/](../kubernetes/portal/) | FastAPI + LangChain + LangGraph + MCP read-only Ops tools (Jenkins, K8s, Prometheus, Loki, Tempo); `OPENAI_API_KEY` via K8s Secret outside Git |
| **Argo CD** | GitOps continuous reconciliation | [argocd/install/values-local.yaml](../kubernetes/argocd/install/values-local.yaml), [argocd/applications/jenkins-{local,dev,prod}.yaml](../kubernetes/argocd/applications/jenkins-local.yaml) | Multi-source Helm + Git repo sync, `prune: true`, `selfHeal: true`, `server.insecure: true` (TLS terminated at Ingress/ALB) |
| **Jenkins Controller** | Stateless CI/CD orchestrator | [jenkins/base/values.yaml](../kubernetes/jenkins/base/values.yaml), [casc/jenkins.yaml](../kubernetes/jenkins/base/casc/jenkins.yaml), `values-{local,dev,prod}.yaml` | Chart `5.15.20`, LTS `2.580.3-jdk21`, `numExecutors: 0`, 12 pinned plugins, 4 dynamic K8s agents, GitHub topic Org Scan (`skipInitialBuildOnFirstBranchIndexing`) |
| **Ansible** | Day-2 ops, backup, restore, verify | [ansible/ansible.cfg](../ansible/ansible.cfg), `ansible/roles/*`, `ansible/inventory/{local,aws}/*` | 4 roles (`jenkins_backup`, `jenkins_restore`, `platform_verify`, `pre_destroy_check`), AES-256 + SHA256 build-history-only backups |
| **Terraform** | AWS IaC (EKS, VPC, IAM, S3, DNS) | `terraform/bootstrap/`, `terraform/modules/*`, `terraform/stack/`, `terraform/environments/{dev,prod}.tfvars.example` | EKS `1.36` Graviton Spot, Pod Identity, 0 NAT Gateways default, free `AES256` SSE-S3, free wildcard ACM cert, \$10 AWS Budget |

---

## 2. Local Kind Profiles (Selective to Protect 16 GB RAM)
- **Profile 1 — Core CI/CD + GitOps**:
  ```bash
  ./scripts/local-up.sh
  helm repo add argo https://argoproj.github.io/argo-helm && helm repo update argo
  helm upgrade --install argocd argo/argo-cd --namespace argocd --version 10.20.12 \
    -f kubernetes/argocd/install/values-local.yaml --wait --timeout 5m
  kubectl apply -f kubernetes/argocd/applications/jenkins-local.yaml
  ```
- **Profile 2 — Metrics**: `kube-prometheus-stack` (`96.9.1`) + `kubernetes/observability/grafana/jenkins-dashboard-cm.yaml` (see [observability.md](observability.md)).
- **Profile 3 — Logs & Traces**: Single-binary `loki` + `tempo` + `alloy` (see [observability.md](observability.md)).
- **Clean Local Teardown**: `./scripts/local-down.sh` (deletes Kind cluster and reclaims 100% RAM).

---

## 3. Helm Base + Multi-Environment Overlay Pattern
Every Helm-deployed workload shares one base `values.yaml` (pinned chart/image/plugins, probes, securityContext) plus thin environment overlays (domain & GitHub org synced from [`aiopspilot.env`](../aiopspilot.env) via `./scripts/apply-config.sh`):
- `values-local.yaml`: Kind `standard` StorageClass, `http://*-local.<domain>`, lightweight resource limits.
- `values-dev.yaml`: `gp3-encrypted` StorageClass, `https://*-dev.<domain>`, AWS EKS dev overlay.
- `values-prod.yaml`: `gp3-encrypted` StorageClass, `https://*.<domain>`, AWS EKS prod overlay (low-cost learning defaults; see [production_recommendations.md](production_recommendations.md)).

---

## 4. Direct Local `helm upgrade` & `kubectl apply` Cheat Sheet
> **GitOps Note**: Argo CD manages Jenkins with `selfHeal: true` from `origin/develop`. Push edits to Git for automatic sync, or pause Argo CD auto-sync when testing unpushed local `helm upgrade` changes.

```bash
# Jenkins Controller + CasC (controller-main, local overlay)
helm upgrade --install jenkins-controller jenkins/jenkins \
  --namespace jenkins-system --version 5.15.20 \
  -f kubernetes/jenkins/base/values.yaml \
  -f kubernetes/jenkins/controllers/controller-main/values-local.yaml \
  --set-file controller.JCasC.configScripts.aiopspilot=kubernetes/jenkins/base/casc/jenkins.yaml

# Argo CD
helm upgrade --install argocd argo/argo-cd \
  --namespace argocd --version 10.20.12 \
  -f kubernetes/argocd/install/values-local.yaml

# Prometheus + Grafana + Node Exporter + kube-state-metrics (Profile 2)
helm upgrade --install kube-prometheus-stack prometheus-community/kube-prometheus-stack \
  --namespace observability --version 96.9.1 \
  -f kubernetes/observability/prometheus/values-local.yaml

# Loki, Tempo, Grafana Alloy (Profile 3)
helm upgrade --install loki grafana/loki --namespace observability --version 6.24.0 -f kubernetes/observability/loki/values-local.yaml
helm upgrade --install tempo grafana/tempo --namespace observability --version 1.16.0 -f kubernetes/observability/tempo/values-local.yaml
helm upgrade --install alloy grafana/alloy --namespace observability --version 0.11.0 -f kubernetes/observability/alloy/values-local.yaml

# Static Manifests (Namespaces, RBAC, NetworkPolicies, Ingress, Grafana Dashboard)
kubectl apply -f kubernetes/namespaces/namespaces.yaml
kubectl apply -f kubernetes/rbac/jenkins-rbac.yaml
kubectl apply -f kubernetes/security/network-policies.yaml
kubectl apply -f kubernetes/ingress/local-ingress.yaml
kubectl apply -f kubernetes/observability/grafana/jenkins-dashboard-cm.yaml
```

---

## 5. Argo CD Multi-Source GitOps
`kubernetes/argocd/applications/jenkins-{local,dev,prod}.yaml` combine the pinned `jenkins/jenkins` (`5.15.20`) Helm chart with our Git repository's `values.yaml`, environment overlay, and `casc/jenkins.yaml` (`fileParameters`), with `prune: true` and `selfHeal: true`.
- **Validated Live**: `aiopspilot-jenkins-local` -> **`Synced` + `Healthy`**.

---

## 6. Gated AWS EKS Deployment (GitHub Actions OIDC or Local CLI — Both Supported)

Both deployment paths share the **exact same** Terraform modules, S3 remote state (`use_lockfile = true`), and `scripts/aws-bootstrap-k8s.sh`, so you can manage `dev` and `prod` in parallel from **GitHub Actions** or **Local CLI** interchangeably.

### Day-0 One-Time Setup (Run Only When Approved for AWS)
```bash
# 1. Configure GitHub dev/prod Environments, Variables & GH_PAT secret (zero AWS resources)
./scripts/setup-github-envs.sh

# 2. Provision Terraform remote state S3 bucket once
(cd terraform/bootstrap && terraform init && terraform apply)

# 3. Create Keyless AWS IAM OIDC role & publish AWS_ROLE_ARN to GitHub Variables (zero static AWS keys!)
./scripts/bootstrap-oidc.sh
```

### Option A — Deploy via GitHub Actions (Recommended after PR Review & Merge to `main`)
1. Merge your PR into `main` (runs CI validation + read-only `plan` check).
2. Open **GitHub → Actions → `Deploy AWS EKS (OIDC)` → Run workflow**:
   - **Environment**: choose **`dev`** or **`prod`**
   - **Action**: choose **`plan`** (read-only), **`deploy`** (Terraform + K8s + Shared HTTPS ALB + 4 Route 53 URLs), or **`destroy`** (clean Ingress/ALB + Terraform destroy + orphan cost check)
   - **Enable Logs & Traces**: `true` (default) or `false`

### Option B — Deploy from Local CLI
1. Copy `terraform/environments/dev.tfvars.example` -> `dev.tfvars` (gitignored) and set your IP `/32` in `allowed_api_cidrs`.
2. Run `./scripts/deploy-aws.sh dev` (or `prod`).
3. Run `ENV_NAME=dev ./scripts/aws-bootstrap-k8s.sh` (or `ENV_NAME=prod`).
4. Tear down cleanly anytime with `./scripts/destroy-aws.sh dev` + `./scripts/cost-check.sh`.

## 7. Upgrades, Rollbacks & SemVer Releases (Banking / Regulated Enterprise Pattern)

AIOpsPilot uses **Explicit Per-Environment Pins in Argo CD** — the standard in regulated enterprises (banking, healthcare, FinTech). Any auditor or Change Advisory Board (CAB) can open the `prod` files (`jenkins-prod.yaml`, `observability-prod.yaml`, `values-prod.yaml`) and see **every exact running version** at a glance.

### How to Upgrade Any Tool (Dev → Prod Promotion)
1. Bump the pinned version in **`dev` only**:
   - **Jenkins LTS**: `controller.image.tag` in `kubernetes/jenkins/controllers/controller-main/values-dev.yaml`
   - **Jenkins Chart**: `targetRevision` in `kubernetes/argocd/applications/jenkins-dev.yaml`
   - **Prometheus / Grafana / Loki / Tempo / Alloy**: `targetRevision` in `kubernetes/argocd/applications/observability-dev.yaml`
2. Validate locally on Kind / in AWS `dev` and open a PR to `main` (all 4 CI checks run).
3. Promote to `prod` by updating the corresponding `*-prod.yaml` pin via PR approval on `main` → run **Actions → `Deploy AWS EKS (OIDC)`** (`prod`).
4. When a **`prod` deploy succeeds**, the workflow **automatically cuts the next `vX.Y.Z` Git tag + GitHub Release** (no release tag is cut until prod passes). For manual minor/major bumps (e.g. `v2.0.0`), use `Create Platform Release (SemVer Tag)`.

### How to Rollback / Restore Any Tool
| Layer | Rollback / Restore Method |
| :--- | :--- |
| **Entire Platform (GitHub Actions)** | Run **Actions → `Deploy AWS EKS (OIDC)`** with **`action: rollback`** and **`target_ref: previous`** (auto-resolves prior verified release tag, or enter any specific `vX.Y.Z` tag) |
| **GitOps Config (Preferred)** | `git revert <commit>` on `main` → Argo CD auto-reconciles back to the previous pinned version |
| **Helm Release (Immediate / Local)** | `helm history <release> -n <ns>` → `helm rollback <release> <rev> -n <ns>` |
| **Jenkins Build History & Keys (Data)** | `export BACKUP_PASSPHRASE="..." && ./scripts/restore.sh` (decrypts AES-256 archive from local or S3 into fresh PVC) |

## Interview Explanation
*"Argo CD reconciles pinned upstream Helm charts together with our Git base values, thin environment overlays, and single CasC file. Promoting a Jenkins LTS or plugin version is a single Git PR—never an ad-hoc `helm upgrade`."*
