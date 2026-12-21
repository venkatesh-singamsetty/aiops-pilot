output "vpc_id" {
  description = "VPC ID."
  value       = module.vpc.vpc_id
}

output "eks_cluster_name" {
  description = "EKS cluster name."
  value       = module.eks.cluster_name
}

output "eks_cluster_endpoint" {
  description = "EKS API server endpoint."
  value       = module.eks.cluster_endpoint
}

output "backup_bucket_name" {
  description = "Encrypted S3 bucket for Jenkins backups (SSE-S3 AES256 + client-side AES-256)."
  value       = module.s3_backup.bucket_name
}

output "jenkins_backup_role_arn" {
  description = "IAM role ARN bound to jenkins-backup-sa via EKS Pod Identity."
  value       = module.iam.jenkins_backup_role_arn
}

output "route53_zone_id" {
  description = "Route 53 Hosted Zone ID (existing or newly created)."
  value       = local.route53_zone_id
}

output "route53_name_servers" {
  description = "NS records (populated only when create_route53_zone = true)."
  value       = var.create_route53_zone ? aws_route53_zone.created[0].name_servers : []
}

output "wildcard_acm_certificate_arn" {
  description = "Free wildcard ACM TLS certificate ARN for *.venkateshsingamsetty.com (all 4 HTTPS URLs)."
  value       = aws_acm_certificate.wildcard.arn
}
