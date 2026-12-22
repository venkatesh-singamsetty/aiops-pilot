# AGENTS.md — AIOpsPilot Universal AI Coding Assistant Guide

This repository uses a **tool-independent agent & skill architecture** under [`.agents/`](.agents/project-guidelines.md) so Antigravity, Claude Code, Cursor, Codex, Windsurf, and GitHub Copilot all follow the exact same engineering standards.

## Mandatory Project Guardrails
1. **Local-First Mandatory**: Develop and live-validate on local Kind (`aiopspilot-local`) before touching AWS. **NEVER provision AWS resources without explicit user approval.**
2. **Zero Secrets in Git**: Pass all credentials (`OPENAI_API_KEY`, `GH_PAT`, `BACKUP_PASSPHRASE`, Jenkins admin) via Kubernetes Secrets, GitHub Secrets, or env vars. Always run `gitleaks detect --source . --no-banner`.
3. **Single Source of Truth Config**: Edit [`aiopspilot.env`](aiopspilot.env) and run `./scripts/apply-config.sh` instead of hardcoding domain names or GitHub orgs.
4. **Banking / Regulated Enterprise GitOps**: Use **explicit per-environment version pins** in `kubernetes/argocd/applications/{jenkins,observability}-{local,dev,prod}.yaml` and `kubernetes/jenkins/controllers/controller-main/values-{local,dev,prod}.yaml`. Promote `dev` → `prod` via PR to `main`.
5. **Cost Guardrails**: Keep both `dev` and `prod` learning defaults minimal (~\$1.92/8h demo: Spot Graviton, 0 NAT, 1 Shared ALB, free wildcard ACM, `AES256` SSE-S3, \$10 AWS Budget). Document enterprise upgrades in `docs/production_recommendations.md`.
6. **Validation Before Commit**: Run `./scripts/validate-local.sh` (Gitleaks, Terraform `fmt`/`validate`, Checkov, Ansible `--syntax-check`) and `python3 -m py_compile portal/app/*.py`.

## Role Guides & Reusable Skills
- Master guidelines: [`.agents/project-guidelines.md`](.agents/project-guidelines.md)
- Role guides (8): `.agents/agents/{architecture,terraform,kubernetes,jenkins,observability,automation,documentation,security-reviewer}.md`
- Reusable skills (13): `.agents/skills/` (including [`aiops-portal-mcp.md`](.agents/skills/aiops-portal-mcp.md) and [`github-repo-governance.md`](.agents/skills/github-repo-governance.md))
