output "bucket_name" {
  description = "Jenkins backup S3 bucket name."
  value       = aws_s3_bucket.backup.bucket
}

output "bucket_arn" {
  description = "Jenkins backup S3 bucket ARN."
  value       = aws_s3_bucket.backup.arn
}
