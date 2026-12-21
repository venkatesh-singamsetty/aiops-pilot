output "state_bucket_name" {
  description = "S3 bucket name for Terraform remote state (encrypted with free AWS-managed AES256)."
  value       = aws_s3_bucket.tf_state.bucket
}
