# Terraform & AWS Infrastructure Guide

> **Status**: Statically validated (`terraform fmt`, `terraform validate`, Checkov `69 passed, 0 failed`). **No AWS resources are provisioned without explicit approval.**

## Module Layout
- **`terraform/bootstrap/`**: Remote state S3 bucket outside EKS (versioned, free AWS-managed `AES256`, TLS-only policy, public access blocked; uses Terraform 1.9+ native S3 lockfile `use_lockfile = true` so no DynamoDB table is needed).
- **`terraform/modules/vpc/`**: 2-AZ VPC, public/private subnets with EKS ELB tags, IGW, restricted default SG, toggleable single NAT Gateway (`enable_nat_gateway = false` demo default; `true` for private-subnet prod), and toggleable 7-day Flow Logs (`enable_flow_logs = false` demo default).
- **`terraform/modules/s3-backup/`**: Dedicated Jenkins backup S3 bucket (free `AES256` SSE-S3 paired with client-side OpenSSL AES-256 archives, versioned, 30-day lifecycle, TLS-only policy).
- **`terraform/modules/iam/`**: Least-privilege IAM roles for EKS cluster, worker nodes, EBS CSI Driver (EKS Pod Identity), and Jenkins S3 backup (`jenkins-backup-sa` scoped strictly to backup bucket ARN).
- **`terraform/modules/eks/`**: EKS `1.31` with KMS secrets encryption, CIDR-validated `allowed_api_cidrs` (rejects `0.0.0.0/0`), 7-day control-plane logs, Launch Template enforcing encrypted `gp3` root volumes + IMDSv2 (`http_tokens = "required"`), Graviton `AL2023_ARM_64_STANDARD` nodes (`t4g`), and core add-ons (`vpc-cni`, `coredns`, `kube-proxy`, `aws-ebs-csi-driver`, `eks-pod-identity-agent`).
- **`terraform/modules/budgets/`**: AWS Monthly Cost Budget guardrail (\$10/mo default, 50% actual / 80% forecasted email alerts).
- **`terraform/environments/{dev,prod}/dns-tls.tf`**: Supports both reusing an existing Route 53 Hosted Zone (`create_route53_zone = false`, default) and creating a new zone for users cloning this repo (`create_route53_zone = true`), plus a **free DNS-validated wildcard ACM TLS certificate** for `*.<domain_name>` (covers all 4 HTTPS URLs).

## Static Validation Commands (\$0 Spend)
```bash
./scripts/validate-local.sh
```
