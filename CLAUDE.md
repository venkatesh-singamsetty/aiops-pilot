# CLAUDE.md — Claude Code Project Instructions

Follow [`AGENTS.md`](AGENTS.md) and [`.agents/project-guidelines.md`](.agents/project-guidelines.md) for all tasks in **AIOpsPilot**.

## Quick Rules for Claude Code
- **Never provision AWS resources** (`terraform apply`, `deploy-aws.sh`, `bootstrap-oidc.sh`) without explicit user approval.
- **Keep secrets outside Git** — verify with `gitleaks detect --source . --no-banner`.
- **Single-file domain/repo sync**: edit `jenkinspilot.env` → `./scripts/apply-config.sh`.
- **Explicit per-env pins**: test upgrades in `*-dev.yaml` before promoting to `*-prod.yaml` via PR to `main`.
- **Validation command**: `./scripts/validate-local.sh` + `python3 -m py_compile portal/app/*.py`.
- **Docs**: Keep flat, zero-duplication guides under `docs/` (`docs/README.md`) and record real issues in `docs/troubleshooting.md`.
