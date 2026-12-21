module "vpc" {
  source = "../../modules/vpc"

  name_prefix          = var.name_prefix
  cluster_name         = var.cluster_name
  vpc_cidr             = var.vpc_cidr
  public_subnet_cidrs  = var.public_subnet_cidrs
  private_subnet_cidrs = var.private_subnet_cidrs
  availability_zones   = var.availability_zones
  enable_nat_gateway   = var.enable_nat_gateway
  enable_flow_logs     = var.enable_flow_logs
}

module "s3_backup" {
  source = "../../modules/s3-backup"

  bucket_name = var.backup_bucket_name
}

module "iam" {
  source = "../../modules/iam"

  name_prefix       = var.name_prefix
  backup_bucket_arn = module.s3_backup.bucket_arn
}

module "eks" {
  source = "../../modules/eks"

  name_prefix                 = var.name_prefix
  cluster_name                = var.cluster_name
  vpc_id                      = module.vpc.vpc_id
  subnet_ids                  = var.enable_nat_gateway ? module.vpc.private_subnet_ids : module.vpc.public_subnet_ids
  cluster_role_arn            = module.iam.eks_cluster_role_arn
  node_role_arn               = module.iam.eks_node_role_arn
  ebs_csi_role_arn            = module.iam.ebs_csi_role_arn
  jenkins_backup_role_arn     = module.iam.jenkins_backup_role_arn
  alb_controller_role_arn     = module.iam.alb_controller_role_arn
  allowed_api_cidrs           = var.allowed_api_cidrs
  node_instance_types         = var.node_instance_types
  node_capacity_type          = var.node_capacity_type
  node_desired_size           = var.node_desired_size
  associate_public_ip_address = !var.enable_nat_gateway
}

module "budgets" {
  source = "../../modules/budgets"

  name_prefix       = var.name_prefix
  monthly_limit_usd = var.monthly_budget_usd
  alert_email       = var.budget_alert_email
}
