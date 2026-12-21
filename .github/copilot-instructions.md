# GitHub Copilot Instructions — AIOpsPilot

Follow [`AGENTS.md`](../AGENTS.md) and [`.agents/project-guidelines.md`](../.agents/project-guidelines.md).

- **Local-First & AWS Gate**: Never suggest running `terraform apply` or provisioning AWS resources without explicit approval; validate locally on Kind first.
- **Security**: Zero secrets in Git; read-only RBAC for `portal-reader-sa`; IMDSv2 + non-root containers + `seccompProfile: RuntimeDefault`; Checkov must pass with `0` failures.
- **GitOps Pinning**: Pin all Helm chart & image versions explicitly per environment (`local`, `dev`, `prod`) in `kubernetes/argocd/applications/` and `kubernetes/jenkins/controllers/controller-main/`.
- **AIOps Portal (`portal/`)**: FastAPI + LangChain + LangGraph + FastMCP (`16` read-only Ops tools); always URL-encode dynamic path segments and keep `recursion_limit` bounded.
- **Validation**: Run `./scripts/validate-local.sh` before opening a PR to `main`.
