# Skill: AWS Cost Review

> Reusable project instruction file (not an autonomous runtime).

- **Purpose**: Keep AWS demo spend within the ~\$3–\$7 / 8-hour estimate and prevent post-teardown billing leaks.
- **Scope**: `terraform/`, `docs/cost/`, `scripts/cost-check.sh`, and `scripts/pre-destroy-check.sh`.
- **Inputs**: Current AWS regional pricing (EKS control plane, EC2 nodes, EBS gp3, NAT Gateway, public IPv4, ALB, S3, CloudWatch).
- **Expected Outputs**: Itemized hourly/8-hour cost table, comparison of at least 2 networking/node options, AWS Budget config, and teardown verification checklist.
- **Rules**:
  - Clearly label estimates as estimates, not guaranteed bills.
  - Check for orphan billable resources after teardown: NAT Gateways, Elastic IPs, ALBs, unattached EBS volumes, CloudWatch log groups, S3 buckets.
  - Never provision AWS resources without explicit user approval.
- **Validation Steps**:
  1. Review `terraform plan` resource counts against `docs/cost/aws-cost-estimate.md`.
  2. Run `scripts/cost-check.sh` post-teardown to confirm zero leftover compute/network/storage charges.
- **Documentation Responsibilities**: Maintain `docs/cost/aws-cost-estimate.md`, `docs/cost/cost-optimization.md`, and `docs/cost/teardown-guide.md`.
