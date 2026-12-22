# 🚀 AIOpsPilot: Local-First GitOps, MELT Observability & Agentic AI Ops Platform

[![CI Static & Security](https://github.com/venkatesh-singamsetty/aiops-pilot/actions/workflows/ci-validation.yml/badge.svg)](https://github.com/venkatesh-singamsetty/aiops-pilot/actions/workflows/ci-validation.yml)
[![Portal GHCR Image](https://github.com/venkatesh-singamsetty/aiops-pilot/actions/workflows/build-portal.yml/badge.svg)](https://github.com/venkatesh-singamsetty/aiops-pilot/actions/workflows/build-portal.yml)
[![Kubernetes](https://img.shields.io/badge/Kubernetes-Kind%20%7C%20EKS%201.36-326CE5?logo=kubernetes&logoColor=white)](docs/terraform_and_aws.md)
[![GitOps](https://img.shields.io/badge/GitOps-Argo%20CD-EF7B4D?logo=argo&logoColor=white)](docs/deployment_and_gitops.md)
[![AIOps & MCP](https://img.shields.io/badge/AIOps-LangGraph%20%2B%2016%20MCP%20Tools-10B981?logo=openai&logoColor=white)](docs/ai_ops_portal.md)
[![Observability](https://img.shields.io/badge/MELT-Prometheus%20%7C%20Loki%20%7C%20Tempo%20%7C%20Grafana-F46800?logo=grafana&logoColor=white)](docs/observability.md)
[![Terraform](https://img.shields.io/badge/Terraform-Managed-7B42BC?logo=terraform&logoColor=white)](docs/terraform_and_aws.md)
[![Auth](https://img.shields.io/badge/IAM-Keyless%20OIDC-FF9900?logo=amazonaws&logoColor=white)](docs/aws_deployment.md)
[![AWS Cost](https://img.shields.io/badge/AWS%20Demo-~%241%2F4h%20%7C%20~%241.92%2F8h-2563EB?logo=amazonaws&logoColor=white)](docs/security_and_cost.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

### 🌐 Platform Endpoints

| Service | 🚀 Production (`prod`) | 🧪 Development (`dev`) | 💻 Local Kind (`local`) |
| :--- | :--- | :--- | :--- |
| **🤖 AIOpsPilot Portal** | https://aiops.venkateshsingamsetty.com | https://aiops-dev.venkateshsingamsetty.com | http://aiops-local.venkateshsingamsetty.com |
| **⚙️ Jenkins CI** | https://jenkins.venkateshsingamsetty.com | https://jenkins-dev.venkateshsingamsetty.com | http://jenkins-local.venkateshsingamsetty.com |
| **🔄 Argo CD GitOps** | https://argocd.venkateshsingamsetty.com | https://argocd-dev.venkateshsingamsetty.com | http://argocd-local.venkateshsingamsetty.com |
| **📊 Grafana (MELT)** | https://grafana.venkateshsingamsetty.com | https://grafana-dev.venkateshsingamsetty.com | http://grafana-local.venkateshsingamsetty.com |
| **📈 Prometheus** | https://prometheus.venkateshsingamsetty.com | https://prometheus-dev.venkateshsingamsetty.com | http://prometheus-local.venkateshsingamsetty.com |

> **👀 Exploring Live Demo (Read-Only Access):**
> - **Argo CD** & **Grafana**: sign in with `demo` / `welcome123` (`role:readonly` / `Viewer`)
> - **Jenkins**: public read-only browsing enabled (view pipelines, stages & logs without login; admin required to build/configure)
> - **AIOpsPilot Portal** & **Prometheus**: read-only by design
>
> **Using this repo with your own domain?** Copy [`.env.example`](./.env.example) to gitignored `.env`, set your `DOMAIN_NAME` (and secrets — see [Credentials Setup Guide](./docs/credentials_setup.md)), then run `./scripts/apply-config.sh` and `./scripts/setup-github-envs.sh`. All manifests default to `example.com`.

- 💻 **Local Deployment Guide (Kind, \$0 Spend):** [docs/local_deployment.md](./docs/local_deployment.md)
- ☁️ **AWS EKS Deployment Guide (Dev & Prod, Keyless OIDC):** [docs/aws_deployment.md](./docs/aws_deployment.md)
- 🔐 **Credentials & Secrets Setup (Direct URLs & Steps):** [docs/credentials_setup.md](./docs/credentials_setup.md)
- 📊 **Platform Resource Dashboard (Per-Env Inventory & AWS Tags):** [docs/dashboard.md](./docs/dashboard.md)
- ⚡ **Clone-and-Run Quickstart:** [QUICKSTART.md](./QUICKSTART.md)
- 🤖 **AI Ops Portal & 16-Tool MCP Playbook:** [docs/ai_ops_portal.md](./docs/ai_ops_portal.md)
- 📚 **Full Documentation Index:** [docs/README.md](./docs/README.md)

---

## 🎯 Project Overview

**AIOpsPilot** is an enterprise-grade, local-first DevOps and Agentic AIOps platform built with **Kubernetes (Kind & AWS EKS `1.36` Graviton)**, **Argo CD GitOps**, **Jenkins Configuration-as-Code (CasC)**, **Full MELT Observability (Prometheus, Loki, Tempo, Alloy, Grafana, Alertmanager → Slack)**, **LangGraph + 16 Read-Only MCP Tools**, and **Stateless Ansible DR**. Engineered around intentional **cost and security trade-offs** (Spot Graviton nodes, 0 NAT Gateways, 1 shared ALB, free wildcard ACM TLS, native S3 state locking, keyless GitHub OIDC, and a \$10 AWS Budget guardrail), it runs identically on a 16 GB laptop (**\$0**) or on AWS EKS (**~\$1.92 / 8h demo**).

- **🤖 Agentic AI Ops Portal (`FastAPI` + `LangGraph` + `FastMCP`):**
  - Live platform health dashboard with configurable auto-refresh (`Off`–`5m`), build history time-window filtering (`15m`–`all`), cluster CPU/Memory & FinOps cost strip, **SRE Alerts & DR** tab, slide-out **Pod Log & Jenkins Console Viewer**, resizable/expandable AI chat, and 1-click **Copy for Slack / Export `.md` Postmortem**.
  - Streaming SSE ReAct agent (`gpt-4o-mini`, `MemorySaver`, `recursion_limit: 15`) with live MCP tool-call trace backed by **16 read-only MCP tools** spanning Jenkins, Kubernetes, Argo CD CRDs, Prometheus, Grafana, Loki, and Tempo — zero cluster mutation risk.
- **🔄 Banking-Grade GitOps & Stateless Jenkins CI:**
  - Single reusable Jenkins CasC definition (`0` controller executors, ephemeral Kubernetes agent pods for Go, Java, Node, and Python) with automatic GitHub topic-filtered Org Scan (`aiopspilot`).
  - Explicit per-environment version pins across `local`, `dev`, and `prod` in Argo CD Applications (`dev` → `prod` promoted via PR to protected `main`).
- **📊 Full MELT Observability & Slack Alerting:**
  - **Metrics**: `kube-prometheus-stack` scraping Jenkins `/prometheus/` + Kubernetes metrics + custom Grafana dashboard.
  - **Logs**: Grafana Alloy streaming structured pod logs to Loki (`2Gi` PVC).
  - **Traces**: Jenkins OpenTelemetry plugin shipping real pipeline build spans through Alloy to Tempo (`1Gi` PVC).
  - **Alerts**: 6 declarative SRE `PrometheusRule` alerts routed via Alertmanager directly to Slack `#alerts` using Kubernetes Secrets.
- **🔐 Keyless OIDC Delivery, Stateless DR & Single-File Portability:**
  - Manual-only AWS deployments (`dev` from any branch, `prod` locked to `main`) with keyless GitHub OIDC, post-prod auto SemVer tagging (`v1.0.0+`), 1-click tag rollback, and Terraform force-unlock workflow.
  - Automated daily Jenkins build-history backups (`jenkins-dr.yml`, `2:00 AM CST` / `08:00 UTC` → AES-256 → S3) + manual DR restore (`workflow_dispatch`), and 1-file portability via [`.env.example`](./.env.example) → `.env` + `./scripts/apply-config.sh`.

---

## 🏗️ Platform Architecture

### 1. End-to-End Platform & AWS EKS Architecture

![AIOpsPilot End-to-End Platform and AWS EKS Architecture](./docs/images/architecture/01_platform_overview.png)

- **Single Shared Ingress / ALB + Free Wildcard TLS:** Route 53 + free wildcard ACM (`*.<domain>`) terminate HTTPS on 1 shared AWS ALB (or local Kind `ingress-nginx`), routing all 5 subdomains into isolated namespaces (`jenkins-system`, `argocd`, `observability`).
- **100% Stateless CI & Ephemeral Agents:** Jenkins controller (`2.580.3-jdk21`) runs with `0` built-in executors, spawning dynamic Kubernetes build pods per job and discovering repositories automatically via GitHub topic `aiopspilot`.
- **Least-Privilege Cloud Identity:** Terraform provisions VPC, EKS `1.36` Graviton (`t4g` Spot), **EKS Pod Identity** (ALB Controller, EBS CSI, S3 Backup), S3 `AES256` encrypted backup bucket, and a \$10 AWS Budget alert.

### 2. Agentic AI Ops & 16-Tool Read-Only MCP Architecture

![AIOpsPilot Agentic AI Ops and 16-Tool Read-Only MCP Architecture](./docs/images/architecture/02_aiops_mcp_architecture.png)

- **16 Read-Only MCP Tools (`portal/app/tools.py` & `mcp_server.py`):** Exposes live inspection tools across **Jenkins** (builds by time window, console logs, queue, agents, plugins), **Kubernetes** (pods, logs, events, PVCs, ingresses), **Argo CD** (application sync/health CRDs), and **MELT** (PromQL, Grafana status, LogQL, Tempo traces) — usable both from the web portal and external MCP clients (`stdio`).
- **Safe ReAct Guardrails:** Enforces read-only Kubernetes RBAC (`portal-reader-sa`), `recursion_limit: 15`, and a triage-first rule when >3 builds fail so the agent never loops or mutates state.

### 3. GitOps Promotion, Keyless AWS OIDC & Release Flow

![AIOpsPilot GitOps Promotion, Keyless AWS OIDC, and Release Flow](./docs/images/architecture/03_gitops_oidc_release_flow.png)

- **4 Required PR Quality Gates (`ci-validation.yml`):** Every PR to `main` must pass **Gitleaks**, **Terraform fmt/validate + TFLint + Checkov**, **Helm lint + kubeconform**, and **Ansible syntax checks**.
- **Manual-Only Keyless OIDC Deployments (`deploy-aws.yml`):** Multi-arch (`arm64`/`amd64`) portal images publish to GHCR; `dev` deploys manually from any branch, while `prod` is locked to `main`, automatically cuts a SemVer tag (`v1.0.0+`), and supports 1-click `action: rollback` and `terraform-unlock.yml`.

### 4. Multi-IDE AI Coding Agent & Skills Architecture (`.agents/`)

![AIOpsPilot Multi-IDE AI Coding Agent and Skills Architecture](./docs/images/architecture/04_agent_skills_architecture.png)

- **Tool-Independent Engineering Standards:** Universal [`AGENTS.md`](./AGENTS.md) and [`.agents/project-guidelines.md`](./.agents/project-guidelines.md) route **GitHub Copilot**, **Cursor**, **Claude Code**, **Windsurf/Codex**, and **Gemini/Antigravity** into **8 specialized role guides** (`.agents/agents/`) and **12 reusable domain skills** (`.agents/skills/`).

---

## 📂 Repository Structure & Technology Stack

```text
aiops-pilot/
├── portal/                   # FastAPI AIOps dashboard (v1.1.0), LangGraph SSE ReAct agent & 16-tool FastMCP server
├── jenkins/                  # Pre-baked multi-arch Jenkins LTS image (VERSION + Dockerfile + 20 pinned DevOps plugins)
├── kubernetes/
│   ├── jenkins/              # Shared base Helm values + CasC + multi-controller overlays (local/dev/prod)
│   ├── argocd/               # Argo CD install values + explicit per-env GitOps Applications (local/dev/prod)
│   ├── observability/        # Prometheus, 6 SRE alerts, Alertmanager->Slack, Grafana, Loki, Tempo, Alloy
│   ├── portal/               # Read-only RBAC, Deployment, Service for AIOpsPilot Portal
│   └── ingress/              # Shared 5-URL Ingress manifests (Kind Nginx + AWS ALB)
├── terraform/
│   ├── bootstrap/            # Remote S3 state bucket (native S3 lockfile)
│   ├── modules/              # Reusable VPC, EKS 1.36, IAM/Pod Identity, S3 Backup, AWS Budgets modules
│   ├── stack/                # Single DRY root module (zero duplicated HCL between dev & prod)
│   └── environments/         # Thin per-env tfvars & backend configs (dev 10.20.0.0/16, prod 10.30.0.0/16)
├── ansible/
│   ├── roles/                # Enterprise roles: jenkins_backup, jenkins_restore, platform_verify, pre_destroy_check
│   ├── inventory/            # Multi-environment inventories (local, aws/dev, aws/prod)
│   └── playbooks/            # jenkins-backup.yml, jenkins-restore.yml, verify.yml, pre-destroy.yml
├── scripts/                  # apply-config.sh, local-up/down.sh, bootstrap-oidc.sh, deploy/destroy-aws.sh, validate-local.sh
├── .github/workflows/        # ci-validation (cached), build-portal, build-jenkins, deploy-aws (OIDC), jenkins-dr, terraform-unlock, release
├── .agents/                  # 8 role guides + 12 reusable domain skills for multi-IDE AI coding agents
└── docs/                     # Dedicated Local & AWS deploy guides + credentials, dashboard & 11 deep-dive docs
```

| Layer | Technologies | Key Highlights |
| :--- | :--- | :--- |
| **Cloud & IaC** | Terraform `1.14.3` (`>= 1.10`), AWS Provider `~> 6.75`, AWS EKS `1.36` (Graviton `t4g`), VPC, ALB, Route 53, ACM, Pod Identity, Budgets | Remote S3 state with native lockfile, 0 NAT Gateways, 1 shared ALB, free wildcard TLS, ~\$1.92/8h demo |
| **GitOps & CI/CD** | Argo CD `10.20.12`, Helm `4.0+`, Jenkins `2.580.3-jdk21` (CasC), GitHub Actions (OIDC + GHCR) | Explicit per-env version pins, dynamic K8s agents (Go/Java/Node/Python), topic Org Scan, 1-click rollback |
| **AIOps & MCP** | Python `3.15`, FastAPI, LangChain `1.9`, LangGraph `1.3.5`, MCP SDK `2.4`, OpenAI `gpt-4o-mini` | 16 read-only MCP tools across Jenkins/K8s/Argo CD/MELT, live SSE streaming, log drawer, postmortem export |
| **Observability** | Prometheus `96.9.1`, Grafana, Loki `6.24.0`, Tempo `1.16.0`, Alloy `0.11.0`, Alertmanager | Full MELT stack with persistent PVCs, Jenkins OTel build traces, 6 SRE alert rules → Slack `#alerts` |
| **Day-2 Ops & DR** | Ansible (`ansible-core 2.16+`), OpenSSL `AES-256`, SHA-256, S3 `SSE-S3` | Stateless build-history-only backups (quiet-down → encrypt → verify), clean-PVC restore |
| **Security & Governance** | Gitleaks, TFLint, Checkov `3.4+`, `kubeconform`, Branch Protection, K8s NetworkPolicies & RBAC | Zero secrets in Git, keyless AWS OIDC, read-only AI RBAC, protected `main` with 4 required CI checks |

---

## 📚 Documentation ([`docs/`](./docs/README.md))

| Guide | Covers |
| :--- | :--- |
| [**Local Deployment Guide**](docs/local_deployment.md) | Reusable clone-and-run Kind setup, `aiopspilot.env` checklist, `/etc/hosts`, Profiles 1–4, passwords, teardown |
| [**AWS EKS Deployment Guide**](docs/aws_deployment.md) | Reusable AWS Dev & Prod setup, OIDC + S3 state bootstrap, GitHub Actions & CLI deploy, rollback, \$0 teardown |
| [**Tool Concepts & Revision Guide**](docs/concepts_and_tutorials.md) | Study & interview guide mapping every tool (K8s, EKS, Terraform, Argo CD, Jenkins, MELT, MCP/LangGraph, Ansible, OIDC) to exact repo files |
| [**Architecture & ADRs**](docs/architecture.md) | High-level & component design, local-to-AWS portability, tool ownership boundaries, ADRs 001–005 |
| [**Deployment & GitOps**](docs/deployment_and_gitops.md) | Platform tool map, Helm base + overlays, banking-grade explicit per-env Argo CD pins, upgrade workflow |
| [**AI Ops Portal & MCP Playbook**](docs/ai_ops_portal.md) | 5th platform URL (`aiops`), all 16 read-only MCP tools, and copy-paste AI troubleshooting prompts |
| [**MELT Observability & Alerts**](docs/observability.md) | Prometheus + 6 SRE alerts + Alertmanager → Slack, Grafana dashboard, Alloy → Loki logs, OTel → Tempo traces |
| [**Jenkins CasC & Pipelines**](docs/jenkins_casc.md) | Single `casc/jenkins.yaml`, 12 pinned plugins, dynamic K8s agents, GitHub topic Org Scan (`aiopspilot`) |
| [**Terraform & AWS Infrastructure**](docs/terraform_and_aws.md) | Modular VPC, EKS `1.36` Graviton, Pod Identity, S3 backup, Route 53/ACM, AWS Budgets |
| [**Stateless Backup & DR**](docs/backup_and_dr.md) | Quiet-down build-history-only Ansible backups (`AES-256` + `SHA-256`), restore procedure, pre-destroy checks |
| [**Security & Cost Optimization**](docs/security_and_cost.md) | Defense-in-depth posture, IAM/RBAC/secrets, ~\$1.92/8h AWS cost breakdown, safe teardown audit |
| [**Production Recommendations**](docs/production_recommendations.md) | Exact low-cost learning compromises vs. enterprise production upgrades (HA, NAT, On-Demand, WAF, KMS, SSO) |
| [**Troubleshooting & Lessons**](docs/troubleshooting.md) | Real engineering issues (`ISSUE-001`–`ISSUE-013`), root causes, and fixes · [Agent Guides](.agents/project-guidelines.md) |
