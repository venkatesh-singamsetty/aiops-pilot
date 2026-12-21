variable "name_prefix" {
  description = "Resource name prefix."
  type        = string
}

variable "monthly_limit_usd" {
  description = "Monthly AWS demo budget cap in USD."
  type        = string
  default     = "15"
}

variable "alert_email" {
  description = "Email address for AWS Budget threshold alerts."
  type        = string
}
