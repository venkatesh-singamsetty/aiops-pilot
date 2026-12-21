# Role: Security Reviewer Guide

> Project guidance file (not an autonomous runtime).

- **Purpose**: Enforce least-privilege access, secrets hygiene, supply-chain pinning, encryption, and static security scanning across Terraform, Kubernetes, Jenkins, and Ansible.
- **Scope**: IAM/Pod Identity, Kubernetes RBAC, NetworkPolicies, container security contexts, Terraform security posture, secret scanning, and Jenkins authentication.
- **Inputs**: Pull requests, Terraform modules, Helm values, CasC configs, Ansible playbooks, and CI scan reports.
- **Expected Outputs**: Security review findings, Checkov/Gitleaks remediation, and updates to `docs/security/security-checklist.md`.
- **Rules**:
  - Zero plaintext secrets, tokens, keys, or passwords in Git.
  - Enforce non-root containers, read-only root filesystems where supported, dropped Linux capabilities, and pinned versions.
  - Restrict AWS ALB / EKS public endpoint access (CIDR allow-listing) and require encryption at rest (EBS gp3, S3, backup archives).
  - Document any justified scanner suppression with a clear rationale.
- **Validation Steps**:
  - `gitleaks detect --source .` passes with zero leaks.
  - `checkov -d terraform/ --framework terraform` passes with no unmitigated high/critical findings.
  - Verify Kubernetes RBAC roles grant only minimum required verbs/resources.
- **Documentation Responsibilities**: Maintain `docs/security/*`.
