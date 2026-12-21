## Summary
<!-- Describe what changed and why -->

## Environment Impact
- [ ] Local (Kind)
- [ ] AWS `dev`
- [ ] AWS `prod` *(requires `main` branch + verified `dev` test)*

## Pre-Merge Checklist
- [ ] `./scripts/validate-local.sh` passed (Gitleaks, Terraform `fmt`/`validate`, Checkov, Ansible)
- [ ] No secrets or hardcoded domains added (`jenkinspilot.env` + `./scripts/apply-config.sh` used)
- [ ] Explicit per-environment version pins updated where applicable
- [ ] Documentation updated (`docs/` / `QUICKSTART.md`) without duplicating content
- [ ] AWS cost impact reviewed (`docs/security_and_cost.md`)
