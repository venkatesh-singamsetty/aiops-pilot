# Terraform — AWS EKS & Platform Infrastructure

Modular Infrastructure-as-Code for provisioning AIOpsPilot on AWS EKS (`1.36`, Spot Graviton, 0 NAT Gateways, 1 Shared ALB, free wildcard ACM TLS, \$10/month AWS Budget).

## Layout

| Path | Purpose |
| :--- | :--- |
| `bootstrap/` | One-time S3 remote state bucket (native S3 lockfile `use_lockfile = true`, no DynamoDB) |
| `stack/` | Root EKS + VPC + IAM Pod Identity + S3 backup + Route 53 + ACM + Budgets composition |
| `modules/vpc/` | Public-subnet VPC (0 NAT Gateways for ~\$0.045/hr cost savings) + VPC Flow Logs |
| `modules/eks/` | EKS `1.36` cluster + Spot Graviton (`t4g.medium`) managed node group + Pod Identity addon |
| `modules/iam/` | EKS Pod Identity roles (AWS Load Balancer Controller, EBS CSI, Jenkins S3 backups) |
| `modules/s3-backup/` | Encrypted S3 bucket (`AES256` SSE-S3, public access blocked, lifecycle retention) |
| `modules/budgets/` | \$10/month AWS Budget guardrail with email alerts |
| `environments/` | `dev` and `prod` `.tfvars.example` and `.backend.hcl.example` templates |

## Variables & Secrets

- Every stack and module defines its inputs in `variables.tf`.
- Copy `environments/dev.tfvars.example` → `environments/dev.tfvars` (gitignored) or run via GitHub Actions (`.github/workflows/deploy-aws.yml`), which injects `vars.DOMAIN_NAME`, `vars.AWS_REGION`, `vars.TF_STATE_BUCKET`, and `secrets.BUDGET_ALERT_EMAIL` automatically.
- `domain_name` and `aws_region` in `*.tfvars.example` are synced from [`../aiopspilot.env`](../aiopspilot.env) via `./scripts/apply-config.sh`.

## Validation

```bash
./scripts/validate-local.sh   # Runs terraform fmt, validate, tflint, and Checkov
```

Full guide: [`docs/terraform_and_aws.md`](../docs/terraform_and_aws.md)
