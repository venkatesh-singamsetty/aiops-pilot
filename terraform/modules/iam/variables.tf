variable "name_prefix" {
  description = "Resource name prefix."
  type        = string
}

variable "backup_bucket_arn" {
  description = "ARN of the Jenkins S3 backup bucket."
  type        = string
}
