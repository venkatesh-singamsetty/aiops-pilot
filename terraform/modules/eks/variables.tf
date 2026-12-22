variable "name_prefix" {
  description = "Resource name prefix."
  type        = string
}

variable "cluster_name" {
  description = "EKS cluster name."
  type        = string
}

variable "kubernetes_version" {
  description = "Pinned EKS Kubernetes version (standard support; leaves 1.37 available for upgrade testing)."
  type        = string
  default     = "1.36"
}

variable "vpc_id" {
  description = "VPC ID where EKS is deployed."
  type        = string
}

variable "subnet_ids" {
  description = "Subnet IDs for EKS control plane and worker nodes (private subnets recommended)."
  type        = list(string)
}

variable "cluster_role_arn" {
  description = "IAM role ARN for EKS control plane."
  type        = string
}

variable "node_role_arn" {
  description = "IAM role ARN for EKS managed node group."
  type        = string
}

variable "ebs_csi_role_arn" {
  description = "IAM role ARN for EBS CSI driver Pod Identity."
  type        = string
}

variable "jenkins_backup_role_arn" {
  description = "IAM role ARN for Jenkins backup Pod Identity."
  type        = string
}

variable "alb_controller_role_arn" {
  description = "IAM role ARN for AWS Load Balancer Controller Pod Identity."
  type        = string
}

variable "allowed_api_cidrs" {
  description = "Restricted CIDR blocks allowed to reach the EKS public API endpoint (never 0.0.0.0/0)."
  type        = list(string)

  validation {
    condition     = length(var.allowed_api_cidrs) > 0 && !contains(var.allowed_api_cidrs, "0.0.0.0/0")
    error_message = "allowed_api_cidrs must specify at least one restricted CIDR and must never include 0.0.0.0/0."
  }
}

variable "node_instance_types" {
  description = "EC2 instance types for the managed node group (Graviton ARM64 recommended for cost)."
  type        = list(string)
  default     = ["t4g.large"]
}

variable "node_ami_type" {
  description = "EKS AMI type matching node architecture."
  type        = string
  default     = "AL2023_ARM_64_STANDARD"
}

variable "node_capacity_type" {
  description = "ON_DEMAND or SPOT."
  type        = string
  default     = "ON_DEMAND"
}

variable "node_desired_size" {
  description = "Desired worker node count."
  type        = number
  default     = 2
}

variable "node_min_size" {
  description = "Minimum worker node count."
  type        = number
  default     = 1
}

variable "node_max_size" {
  description = "Maximum worker node count."
  type        = number
  default     = 3
}

variable "node_disk_size_gb" {
  description = "Encrypted gp3 root volume size (GB) per worker node."
  type        = number
  default     = 20
}

variable "associate_public_ip_address" {
  description = "Assign public IP to worker nodes when running in public subnets without NAT (Option A demo)."
  type        = bool
  default     = true
}
