# Security Posture & AWS Cost Optimization

## 1. Defense-in-Depth Security Checklist
- [x] Zero secrets in Git (`.gitignore` + Gitleaks `no leaks found`).
- [x] Terraform static security (`terraform fmt/validate` + Checkov `77 passed, 0 failed`).
- [x] Restricted EKS API (`allowed_api_cidrs` Terraform validation rejects `0.0.0.0/0`) + IMDSv2 (`http_tokens = "required"`, `hop_limit = 1`).
- [x] EKS Pod Identity for `ebs-csi-controller-sa` and `jenkins-backup-sa` (zero static IAM access keys).
- [x] Namespace isolation (`jenkins-system`/`argocd` at `baseline` PSA; `observability` at `privileged` for host-level telemetry), least-privilege RBAC, and NetworkPolicies.
- [x] Pinned Jenkins LTS (`2.580.3-jdk21-r1`), 20 pre-baked pinned plugins, `0` controller executors, non-root containers, and double-encrypted S3 backups (client-side AES-256 + SSE-S3 `AES256`).
- [x] Live AWS EKS `1.36` Pod Identity, Shared HTTPS ALB, Route 53, and 0-alert verification completed on `dev`.

## 2. AWS Live-Verified Cost Estimate (`us-east-1`, `~$0.24/hr`)

| Component | Option A (Demo Default: Spot, Zero NAT, Shared ALB, Free SSE-S3) | Option B (Prod Toggle: On-Demand, Single NAT, 2x `t4g.large`) |
| :--- | :---: | :---: |
| **EKS Control Plane (8h, K8s 1.36)** | \$0.80 | \$0.80 |
| **Graviton Worker Nodes (2x `t4g.large`, 8h)** | ~\$0.52 (**SPOT** `$0.0322/hr` live, ~52% off) | \$1.08 (`t4g.large` On-Demand) |
| **NAT Gateway (8h + ~5 GB pulls)** | \$0.00 | \$0.59 |
| **1 Shared ALB (`group.name`) + Public IPv4** | \$0.40 | \$0.36 |
| **EBS `gp3` (~98 GiB) + S3 (`AES256`) + 1 KMS Key** | \$0.10 | \$0.11 |
| **CloudWatch Logs (`audit`/`authenticator` only, 7d)** | ~\$0.10 | ~\$0.50 |
| **Estimated 4-Hour Demo / 8-Hour Workday** | **~\$0.96 / 4h (~\$1.92 / 8h)** | **~\$1.72 / 4h (~\$3.44 / 8h)** |

## 3. Intentional Cost Trade-Offs (FinOps Design)
- **EC2 Spot + Multi-Type Pool** (`node_capacity_type = "SPOT"`, `["t4g.large"]`, 8 GB nodes avoid `KubeMemoryOvercommit`): ~65% lower compute cost; safe because Jenkins is stateless via CasC + S3 build-history backups.
- **Single Shared ALB (`alb.ingress.kubernetes.io/group.name: aiopspilot`)**: Routes all 5 HTTPS URLs (Portal, Jenkins, Argo CD, Grafana, Prometheus) through **1 ALB** instead of 5 (saves ~\$1.20/8h or ~\$66+/mo).
- **Zero NAT Default** (`enable_nat_gateway = false`, saves \$0.59/8h or ~\$33/mo; 1-line `true` toggle for private-subnet prod).
- **Free AWS-Managed `AES256` (SSE-S3)** instead of \$1/key/mo Customer-Managed KMS keys on S3 buckets (saves \$2/mo).
- **Lean Security-Only Control-Plane Logs** (`audit`, `authenticator`, 7-day retention): cuts CloudWatch ingestion ~70% while keeping security auditability.
- **Native S3 State Lockfile** (`use_lockfile = true`, \$0 DynamoDB) + **Route 53 Reuse** (`create_route53_zone = false`) + **Free ACM TLS** + **\$10/mo AWS Budget**.

## 4. Safe Teardown & Orphan Resource Audit
Always delete Kubernetes Ingress/ALB resources before running `terraform destroy`, then run `./scripts/destroy-aws.sh` (which executes `./scripts/pre-destroy-check.sh` and `./scripts/cost-check.sh` to verify zero leftover EKS clusters, NAT Gateways, unassociated EIPs, ALBs, or unattached EBS volumes).
