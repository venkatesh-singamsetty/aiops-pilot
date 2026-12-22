data "aws_caller_identity" "current" {}

resource "aws_kms_key" "eks_secrets" {
  description             = "KMS key for EKS Kubernetes secrets envelope encryption"
  deletion_window_in_days = 7
  enable_key_rotation     = true

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "EnableRootAccountPermissions"
        Effect = "Allow"
        Principal = {
          AWS = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:root"
        }
        Action   = "kms:*"
        Resource = "*"
      }
    ]
  })
}

resource "aws_cloudwatch_log_group" "eks_cluster" {
  # checkov:skip=CKV_AWS_338:Demo cluster uses 7-day log retention for cost control
  # checkov:skip=CKV_AWS_158:Default CloudWatch encryption used to avoid extra KMS key cost
  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = 7
}

resource "aws_security_group" "eks_cluster" {
  name        = "${var.name_prefix}-eks-cluster-sg"
  description = "EKS cluster additional security group"
  vpc_id      = var.vpc_id

  egress {
    description = "Allow cluster control plane egress to VPC and AWS APIs"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.name_prefix}-eks-cluster-sg"
  }
}

resource "aws_eks_cluster" "this" {
  # checkov:skip=CKV_AWS_39:Public API endpoint is restricted to operator CIDR via allowed_api_cidrs for remote kubectl access without a bastion host
  # checkov:skip=CKV_AWS_38:allowed_api_cidrs is enforced by Terraform validation block to reject 0.0.0.0/0
  # checkov:skip=CKV_AWS_37:Security audit and authenticator logs enabled; verbose api/controllerManager/scheduler omitted in demo to cut CloudWatch cost ~70%
  # checkov:skip=CKV_AWS_339:EKS 1.36 is active AWS Standard Support (verified via aws eks describe-cluster-versions); Checkov static version list lags AWS
  name     = var.cluster_name
  version  = var.kubernetes_version
  role_arn = var.cluster_role_arn

  # Keep security audit/auth logs only (~70% less CloudWatch ingestion vs all 5 log types)
  enabled_cluster_log_types = ["audit", "authenticator"]

  vpc_config {
    subnet_ids              = var.subnet_ids
    security_group_ids      = [aws_security_group.eks_cluster.id]
    endpoint_private_access = true
    endpoint_public_access  = true
    public_access_cidrs     = var.allowed_api_cidrs
  }

  encryption_config {
    provider {
      key_arn = aws_kms_key.eks_secrets.arn
    }
    resources = ["secrets"]
  }

  access_config {
    authentication_mode                         = "API_AND_CONFIG_MAP"
    bootstrap_cluster_creator_admin_permissions = true
  }

  depends_on = [aws_cloudwatch_log_group.eks_cluster]
}

# Launch template enforcing encrypted gp3 root volume and IMDSv2
resource "aws_launch_template" "eks_nodes" {
  name_prefix = "${var.name_prefix}-eks-node-"

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_size           = var.node_disk_size_gb
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  network_interfaces {
    associate_public_ip_address = var.associate_public_ip_address
    delete_on_termination       = true
  }

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.name_prefix}-eks-node"
    }
  }
}

resource "aws_eks_node_group" "primary" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.name_prefix}-primary"
  node_role_arn   = var.node_role_arn
  # Pin small Spot demo node groups (<=2 nodes) to 1 AZ so EBS gp3 PVCs never strand
  # across AZs when Spot replaces a node; ON_DEMAND or >=3 nodes span all AZs.
  subnet_ids = (var.node_capacity_type == "SPOT" && var.node_desired_size <= 2) ? [var.subnet_ids[0]] : var.subnet_ids

  ami_type       = var.node_ami_type
  capacity_type  = var.node_capacity_type
  instance_types = var.node_instance_types

  launch_template {
    id      = aws_launch_template.eks_nodes.id
    version = aws_launch_template.eks_nodes.latest_version
  }

  scaling_config {
    desired_size = var.node_desired_size
    min_size     = var.node_min_size
    max_size     = var.node_max_size
  }

  update_config {
    max_unavailable = 1
  }

  labels = {
    role = "platform-general"
  }
}

# Core EKS Add-ons (Terraform owns infrastructure add-ons only; Argo CD owns apps)
resource "aws_eks_addon" "vpc_cni" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "vpc-cni"
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_eks_addon" "coredns" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "coredns"
  resolve_conflicts_on_update = "OVERWRITE"
  depends_on                  = [aws_eks_node_group.primary]
}

resource "aws_eks_addon" "kube_proxy" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "kube-proxy"
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_eks_addon" "pod_identity" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "eks-pod-identity-agent"
  resolve_conflicts_on_update = "OVERWRITE"
}

resource "aws_eks_addon" "ebs_csi" {
  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = "aws-ebs-csi-driver"
  resolve_conflicts_on_update = "OVERWRITE"
  depends_on = [
    aws_eks_node_group.primary,
    aws_eks_pod_identity_association.ebs_csi
  ]
}

# EKS Pod Identity Associations
resource "aws_eks_pod_identity_association" "ebs_csi" {
  cluster_name    = aws_eks_cluster.this.name
  namespace       = "kube-system"
  service_account = "ebs-csi-controller-sa"
  role_arn        = var.ebs_csi_role_arn
  depends_on      = [aws_eks_addon.pod_identity]
}

resource "aws_eks_pod_identity_association" "jenkins_backup" {
  cluster_name    = aws_eks_cluster.this.name
  namespace       = "jenkins-system"
  service_account = "jenkins-backup-sa"
  role_arn        = var.jenkins_backup_role_arn
  depends_on      = [aws_eks_addon.pod_identity]
}

resource "aws_eks_pod_identity_association" "alb_controller" {
  cluster_name    = aws_eks_cluster.this.name
  namespace       = "kube-system"
  service_account = "aws-load-balancer-controller"
  role_arn        = var.alb_controller_role_arn
  depends_on      = [aws_eks_addon.pod_identity]
}
