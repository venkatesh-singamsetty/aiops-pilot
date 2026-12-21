# Security Policy

## Supported Versions

| Version | Supported |
| :--- | :---: |
| `v1.x` (`main`) | ✅ |
| `< v1.0.0` | ❌ |

## Security Architecture & Guardrails

**AIOpsPilot** enforces defense-in-depth across local development, CI/CD, Kubernetes, and AWS:

1. **Zero Secrets in Git**:
   - Local `pre-commit` and `pre-push` hooks (`.githooks/`) run **Gitleaks** before any commit or push leaves a developer machine.
   - CI runs **Gitleaks** across full Git history on every PR and push to `main`.
   - All runtime credentials (`OPENAI_API_KEY`, `GH_PAT`, `SLACK_WEBHOOK_URL`, `BACKUP_PASSPHRASE`, Jenkins/Grafana/Argo CD admin passwords) are injected strictly via Kubernetes Secrets or GitHub Secrets.
2. **Keyless AWS Authentication (OIDC)**:
   - GitHub Actions authenticates to AWS via short-lived OIDC tokens (`aws-actions/configure-aws-credentials`) scoped strictly to `venkatesh-singamsetty/aiops-pilot` — zero long-lived IAM access keys.
3. **Least-Privilege Kubernetes & AI Ops RBAC**:
   - The AIOpsPilot Portal and all **16 MCP tools** are strictly **read-only** (`get`/`list` only via `aiops-pilot-portal-readonly` ClusterRole). No AI prompt or tool can mutate cluster state, restart pods, or read Kubernetes Secrets.
   - Workload-level AWS permissions use **EKS Pod Identity** (ALB Controller, EBS CSI, S3 Backup).
4. **Shift-Left Static Analysis & Supply Chain**:
   - Every PR to `main` must pass **Gitleaks**, **Terraform fmt/validate + TFLint + Checkov**, **Helm lint + `kubeconform`**, and **Ansible syntax checks**.
   - **Dependabot** runs weekly grouped updates for Python (`pip`), Docker, Terraform providers, and GitHub Actions.
5. **Encrypted Backups & TLS Everywhere**:
   - Ansible build-history backups are encrypted client-side with `AES-256` + `SHA-256` integrity checksums and stored in S3 with `SSE-S3` + TLS-only bucket policies.
   - All AWS endpoints enforce HTTPS via a wildcard ACM certificate on a single shared ALB.

## Reporting a Vulnerability

If you discover a security vulnerability, please **do not** open a public GitHub issue. Instead, report it privately via [GitHub Security Advisories](https://github.com/venkatesh-singamsetty/aiops-pilot/security/advisories/new).
