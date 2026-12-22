output "eks_cluster_role_arn" {
  description = "IAM role ARN for EKS control plane."
  value       = aws_iam_role.eks_cluster.arn
}

output "eks_node_role_arn" {
  description = "IAM role ARN for EKS managed node group."
  value       = aws_iam_role.eks_nodes.arn
}

output "ebs_csi_role_arn" {
  description = "IAM role ARN for EBS CSI driver via EKS Pod Identity."
  value       = aws_iam_role.ebs_csi.arn
}

output "jenkins_backup_role_arn" {
  description = "Least-privilege IAM role ARN for Jenkins S3 backups."
  value       = aws_iam_role.jenkins_backup.arn
}

output "alb_controller_role_arn" {
  description = "IAM role ARN for AWS Load Balancer Controller via EKS Pod Identity."
  value       = aws_iam_role.alb_controller.arn
}
