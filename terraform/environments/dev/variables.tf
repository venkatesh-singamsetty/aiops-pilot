variable "aws_region" {
  description = "AWS region for EKS deployment."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment identifier (dev)."
  type        = string
  default     = "dev"
}

variable "name_prefix" {
  description = "Prefix for AWS resource names."
  type        = string
  default     = "jenkinspilot-dev"
}

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
  default     = "jenkinspilot-dev-eks"
}

variable "vpc_cidr" {
  description = "Non-overlapping VPC CIDR for dev."
  type        = string
  default     = "10.20.0.0/16"
}

variable "availability_zones" {
  description = "Two Availability Zones in the target region."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "enable_nat_gateway" {
  description = "Option A (false, default): Public subnets without NAT ($0 NAT fee). Option B (true): Private subnets + single NAT Gateway."
  type        = bool
  default     = false
}

variable "allowed_api_cidrs" {
  description = "Operator CIDR block(s) allowed to reach the EKS public API (e.g., [\"YOUR_IP/32\"])."
  type        = list(string)
}

variable "backup_bucket_name" {
  description = "Globally unique S3 bucket name for encrypted Jenkins backups."
  type        = string
}

variable "budget_alert_email" {
  description = "Email address for AWS Budget alerts."
  type        = string
}

variable "monthly_budget_usd" {
  description = "Monthly budget threshold in USD."
  type        = string
  default     = "10"
}

variable "node_instance_types" {
  description = "Graviton instance types (multi-type pool reduces Spot interruptions; ~20% cheaper than x86)."
  type        = list(string)
  default     = ["t4g.medium", "t4g.large"]
}

variable "node_capacity_type" {
  description = "SPOT (default for demo, ~65% EC2 savings) or ON_DEMAND (production)."
  type        = string
  default     = "SPOT"
}

variable "node_desired_size" {
  description = "Desired worker node count."
  type        = number
  default     = 2
}

variable "create_route53_zone" {
  description = "Set false to reuse an existing Route 53 Hosted Zone; set true to create a new one."
  type        = bool
  default     = false
}

variable "domain_name" {
  description = "Root domain name (set in terraform.tfvars or synced from jenkinspilot.env)."
  type        = string
  default     = "example.com"
}
