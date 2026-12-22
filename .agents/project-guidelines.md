# AIOpsPilot Project Guidelines

> **Important Note**: The files under `.agents/` are reusable, tool-independent Markdown instructions and review checklists for human engineers and AI coding assistants. They are **not** an autonomous multi-agent runtime.

## Core Engineering Principles

1. **Local-First Development**: Build and validate locally on Kind (using selective deployment profiles) before provisioning any AWS resources. Never deploy AWS infrastructure without explicit user approval.
2. **Strict Ownership Boundaries**:
   - **Terraform** owns AWS infrastructure (VPC, EKS, IAM/Pod Identity, S3, KMS, Budgets, core EKS add-ons).
   - **Argo CD** owns in-cluster Kubernetes applications (Jenkins, CasC ConfigMaps, RBAC, NetworkPolicies, observability stack).
   - **Helm** packages workloads with shared base values + thin `local`/`aws` overlays.
   - **Jenkins CasC** owns all Jenkins internal configuration (zero ClickOps).
   - **Ansible** owns sequential Day-0/Day-2 operations (bootstrap, quiet-down backup, clean-PVC restore, verification, pre-destroy checks).
3. **Zero Duplication**: Never fork Jenkins CasC or application manifests for local vs. AWS. Use environment overlays only for storage classes, ingress/ALB, credentials/IAM, backup destinations, and retention.
4. **Pinned Versions**: Pin container images (multi-arch `arm64`/`amd64`), Helm chart versions, Terraform provider/module versions, and Jenkins plugin versions.
5. **Security by Default**: No secrets in Git, least-privilege IAM & RBAC, encrypted EBS gp3 & S3 backups, NetworkPolicies, and resource requests/limits on every workload.
6. **Honest Documentation & Live Issue Tracking**:
   - Never mark a feature completed until validated.
   - Log every real issue encountered immediately in `docs/troubleshooting.md`. Never fabricate issues or test results.
7. **Cost Discipline**: Target ~\$1 / 4h (~\$1.92 / 8h) for an AWS demo (`2× t4g.large` Spot Graviton, 0 NAT Gateways, 1 Shared ALB, free wildcard ACM, SSE-S3, \$10 AWS Budget) and ensure clean teardown with zero orphaned billable resources.

## Role & Skill Directory

- **Roles** (`.agents/agents/`): `architecture`, `terraform`, `kubernetes`, `jenkins`, `observability`, `automation`, `documentation`, `security-reviewer`.
- **Skills** (`.agents/skills/`): `terraform-dev-review`, `k8s-troubleshooting`, `helm-development`, `jenkins-casc`, `jenkins-pipelines`, `ansible-playbooks`, `gitops-validation`, `observability-troubleshooting`, `backup-restore-validation`, `aws-cost-review`, `documentation-updates`, `aiops-portal-mcp`, `github-repo-governance`.
