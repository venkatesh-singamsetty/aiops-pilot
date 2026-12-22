# Enterprise Production Recommendations & Cost Trade-Offs

To keep both `dev` and `prod` ultra-low-cost for learning and portfolio demos (**~\$1.92 / 8-hour AWS demo**), AIOpsPilot intentionally makes deliberate cost compromises while preserving clean multi-environment separation (distinct VPC CIDRs, EKS cluster names, Terraform state keys, and URLs).

This guide documents **every compromise made for learning** and the **exact configuration change** required for real enterprise production.

---

## Learning Defaults vs. Enterprise Production Matrix

| Area | Current Learning Default (`dev` & `prod`) | Enterprise Production Recommendation | Exact Knob to Flip | Est. Monthly Cost Impact |
| :--- | :--- | :--- | :--- | :--- |
| **Networking (NAT Gateway)** | `enable_nat_gateway = false` (public subnets + restricted SGs + IMDSv2) | Private subnets with **1 NAT Gateway per AZ** (2–3 AZs) for zero public worker IPs & AZ resilience | `enable_nat_gateway = true` (expand to per-AZ NAT in `modules/vpc`) | +\$33–\$99/mo + \$0.045/GB |
| **Compute (Worker Nodes)** | `2 × t4g.large` **SPOT** | **On-Demand** (or Savings Plans) `3+ × t4g.large` across 3 AZs for controller stability; Spot strictly for ephemeral build agents | `node_capacity_type = "ON_DEMAND"`, `node_desired_size = 3`, dedicated Spot node group for agents | +\$40–\$100/mo |
| **EKS API Endpoint** | Public endpoint restricted to `allowed_api_cidrs` (`/32`) | Private-only EKS API (`endpoint_public_access = false`) accessed via AWS VPN / Direct Connect / Bastion | `endpoint_public_access = false` in `modules/eks/main.tf` | +VPN / Bastion cost |
| **VPC Flow Logs & EKS Logs** | `enable_flow_logs = false`; EKS `["audit", "authenticator"]` (7-day retention) | `enable_flow_logs = true`; all 5 EKS log types (`api`, `audit`, `authenticator`, `controllerManager`, `scheduler`) with 90–365 day retention + KMS | `enable_flow_logs = true`, expand `enabled_cluster_log_types` & `retention_in_days` | +\$15–\$50/mo |
| **S3 Encryption & Replication** | Free AWS-managed `AES256` (SSE-S3) + client-side OpenSSL AES-256; single region | Customer-Managed KMS keys (`aws:kms`) with audit trails + Cross-Region Replication (CRR) for backups | Add `aws_kms_key` + `aws_s3_bucket_replication_configuration` in `modules/s3-backup` | +\$2/mo + cross-region transfer |
| **Secrets Management** | Local K8s Secrets created outside Git | **AWS Secrets Manager** + **External Secrets Operator (ESO)** with automated rotation | Deploy ESO + `ExternalSecret` CRDs via Argo CD | +\$0.40/secret/mo |
| **Ingress & Perimeter** | 1 Shared ALB (`group.name: aiopspilot`) + free ACM TLS | Add **AWS WAF** Web ACL (OWASP Managed Rules + rate limiting) + corporate SSO (OIDC/SAML) in Jenkins & Argo CD | Attach WAF ARN annotation on `aws-ingress.yaml` | +\$15–\$35/mo |
| **Observability Storage** | 3-day Prometheus retention, Alertmanager off, local single-binary Loki/Tempo | **14–30d Prometheus** + **Alertmanager** (PagerDuty/Slack) + **S3-backed Loki & Tempo** (distributed/scalable mode) | `alertmanager.enabled: true`, `retention: 14d`, S3 object store for Loki/Tempo | +\$10–\$30/mo |
| **Jenkins Scaling** | Single controller (`controller-main`) | Multi-controller isolation by team (`controllers/controller-team-b/`) + Karpenter autoscaling for dynamic agent pods | Copy `controllers/controller-main/` + add Argo CD Application | Scales linearly per team |
| **Container Registry & Rollback** | Portal defaults to `:latest` on AWS bootstrap (though `build-portal.yml` also pushes immutable `sha-<commit>` & SemVer tags) | Pin immutable digest/SemVer tags (`:1.0.2` or `@sha256:...`) per environment in GitOps, keep last **5–10** tagged builds + all SemVer releases in GHCR/ECR for instant rollback, and sign images with Cosign | Set `PORTAL_IMAGE=ghcr.io/<org>/aiops-pilot-portal:<semver-or-sha>` (or pin in `kubernetes/portal/deployment.yaml`) | +\$0/mo (GHCR) / ~\$1/mo (ECR) |

---

## How to Explain This in Senior DevOps / Platform Interviews
*"We deliberately engineered `dev` and `prod` with identical modular Terraform, multi-controller Helm overlays, and strict environment isolation (non-overlapping CIDRs `10.20.0.0/16` vs `10.30.0.0/16`, separate state keys, distinct URLs), while keeping learning spend around \$1.92 per 8-hour demo using Spot nodes, zero-NAT public subnets with IMDSv2, free SSE-S3, and a single shared ALB. Every enterprise hardening upgrade—multi-AZ NAT, On-Demand controller nodes, WAF, ESO, and S3-backed Loki/Tempo—is documented as a clean configuration toggle rather than a rewrite."*
