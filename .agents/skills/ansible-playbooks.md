# Skill: Ansible Playbooks

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Write idempotent, well-structured Ansible playbooks and roles for Day-0 bootstrap and Day-2 operational workflows.
- **Scope**: `ansible/playbooks/`, `ansible/roles/`, and `ansible/inventory/`.
- **Inputs**: Target environment inventory (`local` or `aws`), Kubernetes context, backup/restore parameters.
- **Expected Outputs**: Syntax-checked, idempotent playbooks with clear pre-checks and post-checks.
- **Rules**:
  - Do not manage AWS infra (Terraform) or continuous K8s reconciliation (Argo CD).
  - Use `no_log: true` on tasks handling credentials or encryption keys.
  - Fail fast on missing prerequisites or unhealthy targets.
- **Validation Steps**:
  1. `ansible-playbook --syntax-check ansible/playbooks/<playbook>.yml`
  2. Run with `--check` where applicable, then execute against Kind and verify idempotency.
- **Documentation Responsibilities**: Update `docs/deployment/ansible-guide.md` and relevant runbooks in `docs/operations/runbooks/`.
