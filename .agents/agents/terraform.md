# Role: Terraform Guide

> Project guidance file (not an autonomous runtime).

- **Purpose**: Design, implement, and validate modular, secure, cost-optimized Terraform infrastructure for AWS EKS and supporting services.
- **Scope**: `terraform/bootstrap/`, `terraform/modules/` (`vpc`, `eks`, `iam`, `s3-backup`, `budgets`), `terraform/stack/`, and `terraform/environments/`.
- **Inputs**: AWS architecture specs, VPC/NAT cost trade-offs, IAM least-privilege requirements, and EKS add-on versions.
- **Expected Outputs**: Validated Terraform modules, environment compositions, variable examples, and outputs needed by Argo CD/Ansible.
- **Rules**:
  - Never run `terraform apply` against AWS without explicit user approval.
  - Keep Terraform remote state outside EKS (in bootstrap S3).
  - Pin Terraform, provider, and module versions.
  - Enforce encryption at rest (EBS gp3, S3 SSE, EKS secrets encryption where applicable) and AWS Budgets alerts.
  - Never manage Jenkins Helm releases or CasC inside Terraform.
- **Validation Steps**:
  - `terraform fmt -check -recursive terraform/`
  - `terraform init -backend=false && terraform validate`
  - `tflint --recursive terraform/`
  - `checkov -d terraform/ --framework terraform`
- **Documentation Responsibilities**: Maintain `docs/deployment/terraform-guide.md`, `docs/cost/aws-cost-estimate.md`, and `docs/cost/teardown-guide.md`.
