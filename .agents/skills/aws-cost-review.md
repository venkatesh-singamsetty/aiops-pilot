# Skill: AWS Cost Review

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Keep AWS demo spend within the ~\$1.92 / 8-hour estimate and prevent surprise charges or post-teardown billing leaks.
- **Scope**: `terraform/`, `docs/security_and_cost.md`, `scripts/cost-check.sh`, and `scripts/pre-destroy-check.sh`.
- **Inputs**: Current AWS regional pricing (EKS control plane, EC2 nodes, EBS gp3, NAT Gateway, public IPv4, ALB, S3, CloudWatch).
- **Expected Outputs**: Itemized hourly/8-hour cost table, comparison of at least 2 networking/node options, AWS Budget config, and teardown verification checklist.
- **Rules**:
  - **Mandatory EKS Standard-Support Check (Zero Extended-Support Fees)**: Never pin or deploy an EKS version in `EXTENDED_SUPPORT` (AWS charges **\$0.60/hr extra** on top of the \$0.10/hr control plane!). Before provisioning or updating `kubernetes_version` in `terraform/modules/eks/variables.tf`, ALWAYS verify live standard-support versions:
    ```bash
    aws eks describe-cluster-versions --region us-east-1 \
      --query 'clusterVersions[?versionStatus==`STANDARD_SUPPORT`].[clusterVersion,versionStatus,defaultVersion]' --output table
    ```
  - Clearly label estimates as estimates, not guaranteed bills.
  - Check for orphan billable resources after teardown: NAT Gateways, Elastic IPs, ALBs, unattached EBS volumes, CloudWatch log groups, S3 buckets.
  - Never provision AWS resources without explicit user approval.
- **Validation Steps**:
  1. Verify `kubernetes_version` in `terraform/modules/eks/variables.tf` is in `STANDARD_SUPPORT`.
  2. Review `terraform plan` resource counts against `docs/security_and_cost.md`.
  3. Run `scripts/cost-check.sh` post-teardown to confirm zero leftover compute/network/storage charges.
- **Documentation Responsibilities**: Maintain `docs/security_and_cost.md` and `docs/production_recommendations.md`.
