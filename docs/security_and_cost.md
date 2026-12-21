# Security Posture & AWS Cost Optimization

## 1. Defense-in-Depth Security Checklist
- [x] Zero secrets in Git (`.gitignore` + Gitleaks `no leaks found`).
- [x] Terraform static security (`terraform fmt/validate` + Checkov `69 passed, 0 failed`).
- [x] Restricted EKS API (`allowed_api_cidrs` Terraform validation rejects `0.0.0.0/0`) + IMDSv2 (`http_tokens = "required"`, `hop_limit = 1`).
- [x] EKS Pod Identity for `ebs-csi-controller-sa` and `jenkins-backup-sa` (zero static IAM access keys).
- [x] Namespace isolation (`jenkins-system`/`argocd` at `baseline` PSA; `observability` at `privileged` for host-level telemetry), least-privilege RBAC, and NetworkPolicies.
- [x] Pinned Jenkins LTS (`2.580.3-jdk21`), 12 pinned plugins, `0` controller executors, non-root containers, and double-encrypted S3 backups (client-side AES-256 + SSE-S3 `AES256`).
- [ ] Live AWS IAM Pod Identity & ALB CIDR verification *(Phase 10, gated on approval)*.

## 2. AWS 8-Hour Demo Cost Estimate (`us-east-1`, Estimates Only)

| Component | Option A (Demo Default: Spot, Zero NAT, Shared ALB, Free SSE-S3) | Option B (Prod Toggle: On-Demand, Single NAT, 2x `t4g.large`) |
| :--- | :---: | :---: |
| **EKS Control Plane (8h, K8s 1.31)** | \$0.80 | \$0.80 |
| **Graviton Worker Nodes (2x, 8h)** | ~\$0.18 (`t4g.medium` **SPOT**, ~65% off) | \$1.08 (`t4g.large` On-Demand) |
| **NAT Gateway (8h + ~5 GB pulls)** | \$0.00 | \$0.59 |
| **1 Shared ALB (`group.name`) + Public IPv4** | \$0.40 | \$0.36 |
| **EBS `gp3` + S3 (`AES256`) + 1 EKS KMS Key** | \$0.10 | \$0.11 |
| **CloudWatch Logs (`audit`/`authenticator` only, 7d)** | ~\$0.12 | ~\$0.50 |
| **Estimated 8-Hour Total** | **~\$1.60** | **~\$3.44** |

## 3. CricScore-Inspired Cost Trade-Offs
- **EC2 Spot + Multi-Type Pool** (`node_capacity_type = "SPOT"`, `["t4g.medium", "t4g.large"]`): ~65% lower compute cost; safe because Jenkins is stateless via CasC + S3 build-history backups.
- **Single Shared ALB (`alb.ingress.kubernetes.io/group.name: jenkinspilot`)**: Routes Jenkins, Argo CD, and Grafana through **1 ALB** instead of 3 (saves ~\$0.64/8h or ~\$33/mo).
- **Zero NAT Default** (`enable_nat_gateway = false`, saves \$0.59/8h or ~\$33/mo; 1-line `true` toggle for private-subnet prod).
- **Free AWS-Managed `AES256` (SSE-S3)** instead of \$1/key/mo Customer-Managed KMS keys on S3 buckets (saves \$2/mo).
- **Lean Security-Only Control-Plane Logs** (`audit`, `authenticator`, 7-day retention): cuts CloudWatch ingestion ~70% while keeping security auditability.
- **Native S3 State Lockfile** (`use_lockfile = true`, \$0 DynamoDB) + **Route 53 Reuse** (`create_route53_zone = false`) + **Free ACM TLS** + **\$10/mo AWS Budget**.

## 4. Safe Teardown & Orphan Resource Audit
Always delete Kubernetes Ingress/ALB resources before running `terraform destroy`, then run `./scripts/destroy-aws.sh` (which executes `./scripts/pre-destroy-check.sh` and `./scripts/cost-check.sh` to verify zero leftover EKS clusters, NAT Gateways, unassociated EIPs, ALBs, or unattached EBS volumes).
