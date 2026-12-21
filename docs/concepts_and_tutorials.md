# 🎓 Tool Concepts & Revision Guide

A complete study and interview revision guide mapping **every tool in AIOpsPilot** to the **exact engineering concepts we implemented**, the **files to review**, and **why each pattern was chosen**.

---

## 1. Kubernetes (Kind & AWS EKS `1.31` Graviton)

| Concept Used | How We Implemented It | Files to Review |
| :--- | :--- | :--- |
| **Namespace Isolation** | Separated workloads into `jenkins-system`, `argocd`, and `observability` for clean RBAC and blast-radius boundaries. | [`kubernetes/namespaces/`](../kubernetes/namespaces/) |
| **Least-Privilege RBAC** | Created dedicated `ServiceAccount`, `ClusterRole`, and `ClusterRoleBinding` (`aiops-pilot-portal-readonly`) allowing strictly `get`/`list` (zero writes, zero Secret reads). | [`kubernetes/portal/rbac.yaml`](../kubernetes/portal/rbac.yaml) |
| **Ingress Consolidation (Cost + TLS)** | Used 1 Ingress controller (`ingress-nginx` locally; 1 shared AWS ALB via `alb.ingress.kubernetes.io/group.name`) routing all 5 hostnames (`aiops`, `jenkins`, `argocd`, `grafana`, `prometheus`). | [`kubernetes/ingress/local-ingress.yaml`](../kubernetes/ingress/local-ingress.yaml), [`aws-ingress.yaml`](../kubernetes/ingress/aws-ingress.yaml) |
| **Persistent Storage (PVCs)** | Enabled persistent PVCs for Jenkins home, Loki (`2Gi`), and Tempo (`1Gi`) — using Kind `standard` locally and encrypted `gp3-encrypted` StorageClass on AWS EKS. | [`kubernetes/observability/tempo/values-local.yaml`](../kubernetes/observability/tempo/values-local.yaml) |
| **EKS Pod Identity** | Modern AWS replacement for IRSA — binds IAM roles directly to K8s ServiceAccounts (ALB Controller, EBS CSI, Jenkins S3 Backup) without OIDC thumbprint management. | [`terraform/modules/eks/main.tf`](../terraform/modules/eks/main.tf) |

---

## 2. Terraform & AWS Infrastructure

| Concept Used | How We Implemented It | Files to Review |
| :--- | :--- | :--- |
| **Modular Architecture** | Split infrastructure into 5 reusable modules (`vpc`, `eks`, `iam`, `s3-backup`, `budgets`), each with its own `versions.tf`, `variables.tf`, `main.tf`, and `outputs.tf`. | [`terraform/modules/`](../terraform/modules/) |
| **Multi-Environment Isolation** | Separate `dev` (`10.20.0.0/16`) and `prod` (`10.30.0.0/16`) root directories with independent state keys, cluster names, and URLs — both using low-cost learning defaults (~\$1.60/8h). | [`terraform/environments/dev/`](../terraform/environments/dev/), [`prod/`](../terraform/environments/prod/) |
| **Remote S3 State + Native Lockfile** | Used Terraform 1.10+ native S3 state locking (`use_lockfile = true`) instead of DynamoDB (`\$0` extra cost), bootstrapped outside EKS. | [`terraform/bootstrap/`](../terraform/bootstrap/) |
| **Free Wildcard ACM TLS + Route 53** | Provisioned a single free wildcard certificate `*.<DOMAIN_NAME>` validated via Route 53 DNS, with `create_route53_zone` toggle to reuse existing zones or create new ones. | [`terraform/environments/dev/dns-tls.tf`](../terraform/environments/dev/dns-tls.tf) |
| **Cost Guardrails (FinOps)** | Graviton `t4g` Spot nodes, `0` NAT Gateways (`enable_nat_gateway = false`), 1 shared ALB, `AES256` SSE-S3 instead of KMS CMK, and a \$10 AWS Budget email alert. | [`terraform/modules/budgets/main.tf`](../terraform/modules/budgets/main.tf), [`docs/production_recommendations.md`](production_recommendations.md) |
| **Shift-Left IaC Quality** | `terraform fmt -check`, `terraform validate`, `TFLint` (unused declarations + version constraints), and `Checkov 3.4+` with documented cost-tradeoff skips. | [`.github/workflows/ci-validation.yml`](../.github/workflows/ci-validation.yml) |

---

## 3. Argo CD & Banking-Grade GitOps

| Concept Used | How We Implemented It | Files to Review |
| :--- | :--- | :--- |
| **Multi-Source Applications** | Combined upstream Helm charts (Jenkins, Prometheus, Loki, Tempo, Alloy) with our Git repo's values overlays in a single Argo CD Application spec. | [`kubernetes/argocd/applications/`](../kubernetes/argocd/applications/) |
| **Explicit Per-Env Version Pins** | Regulated/banking pattern: `local`, `dev`, and `prod` each have explicit chart/image version pins (`values-{local,dev,prod}.yaml`, `observability-{local,dev,prod}.yaml`). Upgrades are tested in `dev` (`develop`) and promoted to `prod` (`main`) via PR. | [`kubernetes/argocd/applications/observability-prod.yaml`](../kubernetes/argocd/applications/observability-prod.yaml) |
| **Drift Detection & Self-Heal** | Argo CD continuously reconciles cluster state against Git, eliminating manual `kubectl edit` snowflake drift. | [`docs/deployment_and_gitops.md`](deployment_and_gitops.md) |

---

## 4. Jenkins (100% Stateless CasC + Ephemeral K8s Agents)

| Concept Used | How We Implemented It | Files to Review |
| :--- | :--- | :--- |
| **Configuration-as-Code (JCasC)** | Entire Jenkins controller configuration (security, clouds, credentials bindings, OTel, Org Scan) lives in one reusable YAML file — zero ClickOps. | [`kubernetes/jenkins/base/casc/jenkins.yaml`](../kubernetes/jenkins/base/casc/jenkins.yaml) |
| **Zero Controller Executors** | Controller runs `numExecutors: 0`; every build spawns a fresh, ephemeral Kubernetes agent pod (`go`, `java`, `node`, `python`) that terminates immediately after the build. | [`kubernetes/jenkins/base/values.yaml`](../kubernetes/jenkins/base/values.yaml) |
| **GitHub Topic Auto-Discovery** | GitHub Organization Folder automatically scans `GITHUB_OWNER` and builds only repositories tagged with topic `jenkinspilot`. | [`kubernetes/jenkins/base/casc/jenkins.yaml`](../kubernetes/jenkins/base/casc/jenkins.yaml) |
| **Multi-Controller Overlays** | Base Helm values + CasC shared across environments, with thin controller overlays (`values-local.yaml`, `values-dev.yaml`, `values-prod.yaml`) pinning Jenkins `2.580.3-jdk21`. | [`kubernetes/jenkins/controllers/controller-main/`](../kubernetes/jenkins/controllers/controller-main/) |

---

## 5. MELT Observability & Alerting (Prometheus, Grafana, Loki, Tempo, Alloy, Alertmanager)

| Concept Used | How We Implemented It | Files to Review |
| :--- | :--- | :--- |
| **Metrics (Prometheus + ServiceMonitor)** | `kube-prometheus-stack` scrapes Jenkins `/prometheus/` endpoint + Kubernetes cluster/pod metrics; custom Grafana dashboard auto-loaded via ConfigMap sidecar. | [`kubernetes/observability/prometheus/values-local.yaml`](../kubernetes/observability/prometheus/values-local.yaml), [`grafana/jenkins-dashboard-cm.yaml`](../kubernetes/observability/grafana/jenkins-dashboard-cm.yaml) |
| **Logs (Grafana Alloy → Loki)** | Lightweight Grafana Alloy DaemonSet/Deployment collects pod logs across namespaces and ships them to Loki (`2Gi` PVC), queryable via LogQL (`{namespace="jenkins-system"}`). | [`kubernetes/observability/alloy/values-local.yaml`](../kubernetes/observability/alloy/values-local.yaml), [`loki/values-local.yaml`](../kubernetes/observability/loki/values-local.yaml) |
| **Traces (Jenkins OTel → Alloy → Tempo)** | Jenkins OpenTelemetry plugin emits real pipeline & stage spans over OTLP gRPC to Alloy → Tempo (`1Gi` PVC, Service port `3100`). | [`kubernetes/observability/tempo/values-local.yaml`](../kubernetes/observability/tempo/values-local.yaml) |
| **SRE Alerting (PrometheusRule → Alertmanager → Slack)** | 6 declarative SRE alerts (`JenkinsControllerDown`, `JenkinsBuildQueueStuck`, `JenkinsHighJVMMemory`, `PlatformPodCrashLooping`, `PlatformPodNotReady`, `PlatformPVCNearFull`) routed via Alertmanager to Slack `#alerts` using K8s Secret `alertmanager-slack-secret`. | [`kubernetes/observability/prometheus/alerts.yaml`](../kubernetes/observability/prometheus/alerts.yaml) |

---

## 6. Agentic AI Ops Portal (FastAPI, LangGraph & 16-Tool Read-Only MCP)

| Concept Used | How We Implemented It | Files to Review |
| :--- | :--- | :--- |
| **Model Context Protocol (MCP)** | Implemented 16 read-only ops tools once (`portal/app/tools.py`) and exposed them both to the embedded LangGraph agent and as a standalone FastMCP `stdio` server (`mcp_server.py`). | [`portal/app/tools.py`](../portal/app/tools.py), [`portal/app/mcp_server.py`](../portal/app/mcp_server.py) |
| **LangGraph ReAct Agent + Guardrails** | `create_react_agent` with OpenAI `gpt-4o-mini`, `MemorySaver` multi-turn memory, `recursion_limit: 15`, and a triage-first rule when >3 builds fail. | [`portal/app/agent.py`](../portal/app/agent.py) |
| **Live SRE Dashboard UI** | FastAPI + single-page dark dashboard with auto-refresh (`Off`–`5m`), timeframe selector (`15m`–`all`), pulsing outage banner (infra-only), inline Failed/Passed build filters, and 1-click AI triage. | [`portal/app/main.py`](../portal/app/main.py), [`portal/app/static/index.html`](../portal/app/static/index.html) |
| **Multi-Arch GHCR Container Build** | Builds `linux/arm64` (AWS Graviton) + `linux/amd64` with `cache-from: type=gha` and `docker/metadata-action@v5` (`:dev`, `:latest`, `:vX.Y.Z`, `:sha-<short>`). | [`portal/Dockerfile`](../portal/Dockerfile), [`.github/workflows/build-portal.yml`](../.github/workflows/build-portal.yml) |

---

## 7. Ansible (Day-2 Automation & Stateless DR)

| Concept Used | How We Implemented It | Files to Review |
| :--- | :--- | :--- |
| **Enterprise Role Structure** | Organized Day-2 ops into 4 reusable roles (`jenkins_backup`, `jenkins_restore`, `platform_verify`, `pre_destroy_check`) with `defaults/`, `tasks/`, and Jinja2 `templates/`. | [`ansible/roles/`](../ansible/roles/) |
| **Multi-Environment Inventories** | Separate inventories for `local`, `aws/dev`, and `aws/prod` auto-synced by `./scripts/apply-config.sh`. | [`ansible/inventory/`](../ansible/inventory/) |
| **Stateless Build-History-Only Backup** | Because Jenkins config/jobs live in Git (CasC), backups quiet-down Jenkins and archive *only* `builds/` (excluding workspaces/artifacts), `nextBuildNumber`, and encryption keys → `AES-256` encrypted → `SHA-256` verified. | [`ansible/roles/jenkins_backup/tasks/main.yml`](../ansible/roles/jenkins_backup/tasks/main.yml) |

---

## 8. GitHub Actions, Keyless OIDC, Security & Multi-IDE Agents

| Concept Used | How We Implemented It | Files to Review |
| :--- | :--- | :--- |
| **Keyless AWS OIDC** | GitHub Actions exchanges short-lived JWTs for temporary AWS STS credentials via IAM OIDC — zero static AWS keys in GitHub Secrets. | [`scripts/bootstrap-oidc.sh`](../scripts/bootstrap-oidc.sh), [`.github/workflows/deploy-aws.yml`](../.github/workflows/deploy-aws.yml) |
| **Branch Protection & Environments** | Protected `main` requires 4 CI checks; `dev` deploys manually from any branch; `prod` is locked to `main`, auto-tags SemVer `vX.Y.Z`, and supports 1-click `action: rollback` + `terraform-unlock.yml`. | [`scripts/setup-github-envs.sh`](../scripts/setup-github-envs.sh), [`.github/workflows/terraform-unlock.yml`](../.github/workflows/terraform-unlock.yml) |
| **Local + CI Secret Protection + Dependabot** | Versioned `.githooks/pre-commit` & `pre-push` (Gitleaks), CI Gitleaks, and weekly grouped Dependabot PRs across `pip`, `docker`, `terraform`, and `github-actions`. | [`.githooks/`](../.githooks/), [`.github/dependabot.yml`](../.github/dependabot.yml), [`SECURITY.md`](../SECURITY.md) |
| **Universal AI Coding Agent Architecture** | Tool-independent `AGENTS.md` + `.agents/project-guidelines.md` + 8 role guides + 12 reusable domain skills supporting Copilot, Cursor, Claude Code, Windsurf, and Antigravity. | [`AGENTS.md`](../AGENTS.md), [`.agents/project-guidelines.md`](../.agents/project-guidelines.md) |
