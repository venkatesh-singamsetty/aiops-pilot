variable "aws_region" {
  description = "AWS region for EKS deployment."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment identifier (prod)."
  type        = string
  default     = "prod"
}

variable "name_prefix" {
  description = "Prefix for AWS resource names."
  type        = string
  default     = "jenkinspilot-prod"
}

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
  default     = "jenkinspilot-prod-eks"
}

variable "vpc_cidr" {
  description = "Non-overlapping VPC CIDR for prod (distinct from dev 10.20.0.0/16)."
  type        = string
  default     = "10.30.0.0/16"
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDRs for prod."
  type        = list(string)
  default     = ["10.30.1.0/24", "10.30.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "Private subnet CIDRs for prod."
  type        = list(string)
  default     = ["10.30.11.0/24", "10.30.12.0/24"]
}

variable "enable_flow_logs" {
  description = "Disabled by default for low-cost learning; set true for enterprise prod (see docs/production_recommendations.md)."
  type        = bool
  default     = false
}

variable "availability_zones" {
  description = "Two Availability Zones in the target region."
  type        = list(string)
  default     = ["us-east-1a", "us-east-1b"]
}

variable "enable_nat_gateway" {
  description = "Disabled by default for low-cost learning ($0 NAT); set true for enterprise prod (see docs/production_recommendations.md)."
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
  description = "Monthly budget threshold in USD (low-cost learning default; increase for real prod)."
  type        = string
  default     = "10"
}

variable "node_instance_types" {
  description = "Graviton Spot pool for low-cost learning; switch to t4g.large On-Demand for real prod."
  type        = list(string)
  default     = ["t4g.medium", "t4g.large"]
}

variable "node_capacity_type" {
  description = "SPOT for low-cost learning (~65% savings); set ON_DEMAND for enterprise prod."
  type        = string
  default     = "SPOT"
}

variable "node_desired_size" {
  description = "Desired worker node count (2 for low-cost learning; 3+ across 3 AZs for enterprise prod)."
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
