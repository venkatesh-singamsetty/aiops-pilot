# 📊 AIOpsPilot Platform Resource Dashboard (Per Environment)

Complete inventory of every **AWS**, **Kubernetes**, **GitHub Actions**, and **Local** resource created by AIOpsPilot across `local`, `dev`, and `prod`, along with **cost allocation tags**, **endpoints**, and **teardown verification**.

## 🚦 Live AWS Deployment Status *(Auto-Updated by `deploy-aws.yml`)*

<!-- LIVE-STATUS-START -->
| Environment | Status | EKS Cluster | Last Action | Updated (CST) | Ref / Tag |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **`dev`** | 🟢 ACTIVE (~\$0.24/hr) | `aiopspilot-dev-eks` | `deploy` | 2026-12-22 10:31 AM CST | `8480474` |
| **`prod`** | ⚪ DESTROYED (\$0) | `aiopspilot-prod-eks` | `destroy` | — | `v1.0.0` |
<!-- LIVE-STATUS-END -->

---

## 1. Environment Overview & Cost Matrix

| Attribute | 💻 Local (`local`) | 🧪 AWS Dev (`dev`) | 🚀 AWS Prod (`prod`) |
| :--- | :--- | :--- | :--- |
| **Cluster** | Kind `aiopspilot-local` (`v1.36.4`) | EKS `aiopspilot-dev-eks` (`1.36`) | EKS `aiopspilot-prod-eks` (`1.36`) |
| **VPC CIDR** | Docker bridge (`127.0.0.1`) | `10.20.0.0/16` (0 NAT Gateways) | `10.30.0.0/16` (0 NAT Gateways) |
| **Nodes** | 1 local control-plane container | 2× Spot Graviton (`t4g.large`) | 2× Spot Graviton (`t4g.large`) |
| **Ingress / TLS** | `ingress-nginx` (HTTP port 80) | 1 Shared AWS ALB + free ACM `*.<domain>` | 1 Shared AWS ALB + free ACM `*.<domain>` |
| **Deploy Branch Policy** | Any local branch | Manual (`workflow_dispatch`, any branch) | Manual (`workflow_dispatch`, **`main` only**) |
| **Estimated Cost** | **\$0.00** | **~\$0.24/hr (~\$1.92 / 8h demo)** | **~\$0.24/hr (~\$1.92 / 8h demo)** |
| **Teardown Target** | `./scripts/local-down.sh` (**\$0**) | `action: destroy` (**\$0**) | `action: destroy` (**\$0**) |

---

## 2. AWS Resource Inventory & Cost Allocation Tags

**Every** AWS resource created by AIOpsPilot carries consistent tags so you can isolate AIOpsPilot cleanly from other workloads in **AWS Resource Groups** and **AWS Cost Explorer**:

| Tag Key | Value | Applied By |
| :--- | :--- | :--- |
| `Project` | `AIOpsPilot` | Terraform `default_tags`, ALB Ingress annotations, OIDC bootstrap script |
| `Environment` | `bootstrap` · `dev` · `prod` | Terraform `default_tags` & ALB Ingress annotations |
| `ManagedBy` | `Terraform` · `Kubernetes` · `Script` | Provider / controller / script that owns the resource |

> **FinOps Tip**: Activate `Project` and `Environment` under **AWS Billing → Cost Allocation Tags** once so AWS Cost Explorer breaks down `Project = AIOpsPilot` separately from other projects in your AWS account.

### 2a. One-Time Bootstrap Resources (`Environment=bootstrap`, \$0 idle)
| Resource | Name Pattern | Purpose | Managed By |
| :--- | :--- | :--- | :--- |
| **S3 Bucket** | `aiopspilot-tf-state-<ACCOUNT_ID>` | Terraform remote state + native S3 lockfile (`use_lockfile = true`, SSE-S3 `AES256`) | `terraform/bootstrap` |
| **IAM OIDC Provider** | `token.actions.githubusercontent.com` | Keyless GitHub Actions federation (reused if already present) | `scripts/bootstrap-oidc.sh` |
| **IAM Role** | `aiopspilot-github-actions-role` | Repo-scoped deployment role (`AWS_ROLE_ARN` GitHub Variable) | `scripts/bootstrap-oidc.sh` |

### 2b. Per-Environment AWS Stack Resources (`terraform/stack` + `aws-bootstrap-k8s.sh`)
| Category | AWS Resource | Name Pattern (`<env>` = `dev` \| `prod`) | Notes |
| :--- | :--- | :--- | :--- |
| **Networking** | VPC + 2 Public Subnets + IGW + Route Table | `aiopspilot-<env>-vpc` | 0 NAT Gateways (saves ~\$32/mo/AZ) |
| **Compute** | EKS Cluster (`1.36`) + Managed Spot Node Group | `aiopspilot-<env>-eks` (`t4g.large` Spot) | API restricted to `allowed_api_cidrs` (no `0.0.0.0/0`) |
| **Identity** | EKS Pod Identity Roles (3) | ALB Controller, EBS CSI Driver, Jenkins S3 Backup | Zero static IAM keys |
| **Storage** | S3 Backup Bucket | `aiopspilot-<env>-backups-<ACCOUNT_ID>` | `AES256` SSE-S3 + client-side OpenSSL `AES-256-CBC` |
| **DNS & TLS** | ACM Wildcard Cert + 5 Route 53 ALIAS A Records | `*.<DOMAIN_NAME>` → Shared ALB | Free wildcard TLS + free ALIAS records |
| **Load Balancing** | 1 Shared Application Load Balancer + Target Groups | `alb.ingress.kubernetes.io/group.name: aiopspilot` | Tagged `Project=AIOpsPilot,Environment=<env>` |
| **FinOps** | AWS Monthly Cost Budget | `aiopspilot-<env>-monthly-cost-guardrail` | \$10/mo limit (50% actual + 80% forecasted email alerts) |

---

## 3. Kubernetes Workloads & Namespaces (Identical Across Local / Dev / Prod)

| Namespace | Workload / Chart | Pinned Version | Role |
| :--- | :--- | :--- | :--- |
| `jenkins-system` | `jenkins-controller` (`jenkins/jenkins`) | Chart `5.15.20` / LTS `2.580.3-jdk21` | Stateless CasC controller (`0` built-in executors, dynamic K8s agents) |
| `jenkins-system` | `aiops-pilot-portal` | `v1.1.0` (`python:3.15-slim`) | FastAPI + LangGraph SSE + 16 read-only MCP tools (`100m/256Mi`) |
| `argocd` | `argocd` (`argo/argo-cd`) | Chart `10.20.12` | GitOps controller with per-env explicit version pins |
| `observability` | `kube-prometheus-stack` | Chart `96.9.1` | Prometheus + Grafana + Alertmanager (→ Slack `#alerts`) + 6 SRE alerts |
| `observability` | `loki` (`grafana/loki`) | Chart `6.24.0` | Single-binary log aggregation (`2Gi` PVC) |
| `observability` | `tempo` (`grafana/tempo`) | Chart `1.16.0` | Distributed OpenTelemetry build trace store (`1Gi` PVC) |
| `observability` | `alloy` (`grafana/alloy`) | Chart `0.11.0` | Unified pod log shipper (→ Loki) & OTLP collector (→ Tempo) |
| `ingress-nginx` / `kube-system` | `ingress-nginx` (Kind) / `aws-load-balancer-controller` (EKS) | `v1.12.1` / latest | Single shared Ingress routing all 5 subdomains |

---

## 4. GitHub Actions Workflows & Configuration

| Workflow | File | Trigger | Purpose |
| :--- | :--- | :--- | :--- |
| **CI Static & Security** | `.github/workflows/ci-validation.yml` | PR / Push | Gitleaks, Terraform `fmt`/`validate`, TFLint, Checkov, Helm lint, `kubeconform`, Ansible syntax, Trivy |
| **Portal GHCR Image** | `.github/workflows/build-portal.yml` | Push (`portal/**`) | Builds & pushes multi-arch (`arm64`/`amd64`) portal image to GHCR |
| **Pre-Baked Jenkins GHCR Image** | `.github/workflows/build-jenkins.yml` | Push (`jenkins/**`) | Builds & pushes multi-arch (`arm64`/`amd64`) Jenkins image with 12 pre-baked plugins (~25s boot) |
| **Deploy AWS EKS (OIDC)** | `.github/workflows/deploy-aws.yml` | Manual (`workflow_dispatch`) | `plan`, `deploy`, `rollback`, `destroy` for `dev` and `prod` |
| **Jenkins Backup & Restore (DR)** | `.github/workflows/jenkins-dr.yml` | Daily `2:00 AM CST` (`08:00 UTC`) + Manual | Automated encrypted S3 backup + manual DR restore |
| **Terraform Force Unlock** | `.github/workflows/terraform-unlock.yml` | Manual (`workflow_dispatch`) | Emergency remote state lock recovery |
| **Release** | `.github/workflows/release.yml` | SemVer Tag (`v*.*.*`) | Publishes GitHub Release notes |

---

## 5. Orphan Resource Verification Command (Post-Teardown)
Verify **\$0 spend** after `destroy` by checking all `Project=AIOpsPilot` resources:
```bash
./scripts/cost-check.sh
aws resourcegroupstaggingapi get-resources \
  --tag-filters Key=Project,Values=AIOpsPilot \
  --query 'ResourceTagMappingList[].ResourceARN' --output table
```
