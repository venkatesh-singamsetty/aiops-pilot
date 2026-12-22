variable "bucket_name" {
  description = "Globally unique S3 bucket name for Jenkins encrypted backups."
  type        = string
}

variable "force_destroy" {
  description = "Allow Terraform destroy to delete non-empty backup bucket (set false in production)."
  type        = bool
  default     = false
}

variable "backup_retention_days" {
  description = "Days before expiring old backup objects."
  type        = number
  default     = 30
}
