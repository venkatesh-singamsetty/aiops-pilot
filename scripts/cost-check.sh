#!/usr/bin/env bash
set -euo pipefail

# Audits common AWS resources that remain billable after an incomplete EKS teardown.
REGION="${AWS_REGION:-us-east-1}"
echo "=== JenkinsPilot AWS Cost & Orphan Resource Audit ($REGION) ==="

if ! command -v aws >/dev/null 2>&1; then
  echo "[ERROR] aws CLI not installed."
  exit 1
fi

echo "--- EKS Clusters ---"
aws eks list-clusters --region "$REGION" --output table

echo "--- NAT Gateways (available) ---"
aws ec2 describe-nat-gateways --region "$REGION" --filter Name=state,Values=available \
  --query 'NatGateways[*].[NatGatewayId,State,SubnetId]' --output table

echo "--- Unassociated Elastic IPs ---"
aws ec2 describe-addresses --region "$REGION" \
  --query 'Addresses[?AssociationId==null].[PublicIp,AllocationId]' --output table

echo "--- Load Balancers (ALB/NLB) ---"
aws elbv2 describe-load-balancers --region "$REGION" \
  --query 'LoadBalancers[*].[LoadBalancerName,Type,State.Code]' --output table

echo "--- Unattached (available) EBS Volumes ---"
aws ec2 describe-volumes --region "$REGION" --filters Name=status,Values=available \
  --query 'Volumes[*].[VolumeId,Size,VolumeType,CreateTime]' --output table
