# Skill: Terraform Development & Review

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Standardize authoring, formatting, security scanning, and reviewing Terraform modules and AWS environments.
- **Scope**: All `.tf` and `.tfvars.example` files under `terraform/`.
- **Inputs**: AWS architectural requirements, cost bounds, IAM/network security policies.
- **Expected Outputs**: Modular Terraform code (`variables.tf`, `main.tf`, `outputs.tf`, `versions.tf`), passing `fmt`, `validate`, `tflint`, and `checkov`.
- **Rules**:
  - Pin Terraform and provider version constraints.
  - Keep state outside EKS (`terraform/bootstrap/`).
  - Tag all AWS resources with `Project=JenkinsPilot`, `Environment`, and `ManagedBy=Terraform`.
  - Never run `terraform apply` without explicit user approval.
- **Validation Steps**:
  1. `terraform fmt -check -recursive terraform/`
  2. `terraform init -backend=false && terraform validate`
  3. `tflint --recursive terraform/`
  4. `checkov -d terraform/ --framework terraform`
- **Documentation Responsibilities**: Update `docs/deployment/terraform-guide.md` and `docs/cost/aws-cost-estimate.md`.
