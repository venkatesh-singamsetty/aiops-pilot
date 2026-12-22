# 📚 AIOpsPilot Documentation

All platform documentation is organized into **15 focused, zero-duplication guides** under `docs/` (plus the root [**QUICKSTART.md**](../QUICKSTART.md) 2-path launchpad).

| Guide | What It Covers |
| :--- | :--- |
| [**Local Deployment Guide**](local_deployment.md) | Reusable clone-and-run Kind setup, `.env` checklist, `/etc/hosts`, Profiles 1–4, logins, teardown |
| [**AWS EKS Deployment Guide**](aws_deployment.md) | Reusable AWS Dev & Prod setup, OIDC + S3 state bootstrap, GitHub Secrets/Vars, GitHub Actions & CLI deploy, rollback, \$0 teardown |
| [**Credentials & Secrets Setup**](credentials_setup.md) | Step-by-step URLs & instructions to generate `GH_PAT`, `OPENAI_API_KEY`, `BACKUP_PASSPHRASE`, `SLACK_WEBHOOK_URL`, and admin credentials |
| [**Platform Resource Dashboard**](dashboard.md) | Per-environment resource inventory (Local / Dev / Prod), AWS cost allocation tags, workflows, and post-teardown orphan audit |
| [**Tool Concepts & Revision Guide**](concepts_and_tutorials.md) | Study & interview guide mapping every tool (K8s, EKS, Terraform, Argo CD, Jenkins, MELT, MCP/LangGraph, Ansible, OIDC) to exact repo files |
| [**Architecture & ADRs**](architecture.md) | High-level & component design, local-to-AWS portability, tool ownership boundaries, and ADRs 001–005 |
| [**Deployment & GitOps**](deployment_and_gitops.md) | Selective Kind profiles, Argo CD multi-source GitOps, Helm base + overlays, banking-grade explicit per-env version pins |
| [**AI Ops Portal & MCP Playbook**](ai_ops_portal.md) | 5th platform URL (`aiops`), 16 read-only MCP/LangGraph tools, and full AI troubleshooting question playbook |
| [**MELT Observability & Alerts**](observability.md) | Prometheus + 6 SRE alerts + Alertmanager → Slack, Grafana dashboard, Alloy → Loki logs, Jenkins OTel → Tempo traces |
| [**Jenkins CasC & Pipelines**](jenkins_casc.md) | Single `casc/jenkins.yaml`, 12 pinned plugins, dynamic K8s agents, GitHub topic Org Scan (`aiopspilot`), sample pipelines |
| [**Terraform & AWS Infrastructure**](terraform_and_aws.md) | Bootstrap state, VPC, EKS `1.36` Graviton, Pod Identity, S3, Route 53 (`create_route53_zone` toggle), free ACM TLS, Budgets |
| [**Stateless Backup & DR**](backup_and_dr.md) | Quiet-down build-history-only Ansible backups (`AES-256` + `SHA-256`), live DR restore proof, verify & pre-destroy |
| [**Security & Cost Optimization**](security_and_cost.md) | Defense-in-depth checklist, IAM/RBAC/secrets, ~\$1.92/8h AWS cost matrix, safe teardown |
| [**Production Recommendations**](production_recommendations.md) | Exact compromises made for low-cost learning vs. enterprise production upgrades (HA, NAT, On-Demand, SSO, KMS, WAF) |
| [**Troubleshooting & Lessons**](troubleshooting.md) | All 20 real issues encountered (`ISSUE-001`–`ISSUE-020`), resolution log, and lessons learned |

> Looking for the fastest launchpad? Start with [**QUICKSTART.md**](../QUICKSTART.md), [**Local Deployment**](local_deployment.md), or [**AWS Deployment**](aws_deployment.md).

## 📂 Component Folder READMEs & Templates

| Folder / File | Purpose |
| :--- | :--- |
| [**`terraform/README.md`**](../terraform/README.md) | AWS EKS, VPC, IAM Pod Identity, S3, ACM, and Budgets IaC layout & variables |
| [**`kubernetes/README.md`**](../kubernetes/README.md) | Kind/EKS manifests, Argo CD apps, Jenkins CasC, MELT observability, and K8s Secrets |
| [**`ansible/README.md`**](../ansible/README.md) | Stateless Jenkins encrypted backup/restore, verification, and pre-destroy playbooks |
| [**`portal/README.md`**](../portal/README.md) | AI Ops Portal (FastAPI + LangGraph + 16 MCP tools) |
| [**`scripts/README.md`**](../scripts/README.md) | All lifecycle, config sync (`apply-config.sh`), GitHub setup, and validation scripts |
| [**`.env.example`**](../.env.example) | Single local config & secrets template (`cp .env.example .env`) for Local Kind & AWS EKS |
