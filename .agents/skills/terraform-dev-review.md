# Skill: Terraform Development & Review

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Standardize authoring, formatting, security scanning, and reviewing Terraform modules and AWS environments.
- **Scope**: All `.tf` and `.tfvars.example` files under `terraform/`.
- **Inputs**: AWS architectural requirements, cost bounds, IAM/network security policies.
- **Expected Outputs**: Modular Terraform code (`variables.tf`, `main.tf`, `outputs.tf`, `versions.tf`), passing `fmt`, `validate`, `tflint`, and `checkov`.
- **Rules**:
  - Pin Terraform (`>= 1.10.0` for native S3 lockfile) and provider version constraints in every root and module (`versions.tf`).
  - Keep `dev` and `prod` DRY using the single root stack (`terraform/stack/`) + thin per-env `terraform/environments/{dev,prod}.tfvars.example` & `-backend-config`.
  - **EKS Standard-Support Only**: Always verify `kubernetes_version` in `terraform/modules/eks/variables.tf` is in AWS `STANDARD_SUPPORT` (via `aws eks describe-cluster-versions`) to avoid **\$0.60/hr** extended-support fees, and keep `kubernetes/kind-config.yaml` (`kindest/node:v1.XX.0`) matched.
  - Keep state outside EKS (`terraform/bootstrap/`).
  - Tag all AWS resources with `Project=AIOpsPilot`, `Environment`, and `ManagedBy=Terraform`.
  - Never run `terraform apply` without explicit user approval.
- **Validation Steps**:
  1. `terraform fmt -check -recursive terraform/`
  2. `(cd terraform/bootstrap && terraform init -backend=false && terraform validate) && (cd terraform/stack && terraform init -backend=false && terraform validate)`
  3. `tflint --chdir=terraform --recursive`
  4. `checkov -d terraform/ --framework terraform --compact`
- **Documentation Responsibilities**: Update `docs/terraform_and_aws.md` and `docs/security_and_cost.md`.
