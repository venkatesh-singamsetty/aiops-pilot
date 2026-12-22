terraform {
  required_version = ">= 1.10.0"

  # Configured dynamically via -backend-config=environments/<env>.backend.hcl (or CI flags)
  backend "s3" {}

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.75"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project     = "AIOpsPilot"
      Environment = var.environment
      ManagedBy   = "Terraform"
    }
  }
}
