locals {
  common_tags = {
    Environment = var.environment
    Project     = "opsfleet"
    ManagedBy   = "terraform"
    Terraform   = "true"
    Owner       = "devops-team"
  }

  vpc_tags = merge(local.common_tags, {
    Name = "${var.cluster_name}-vpc"
  })

  eks_tags = merge(local.common_tags, {
    "kubernetes.io/cluster/${var.cluster_name}" = "owned"
  })

  karpenter_tags = merge(local.common_tags, {
    "karpenter.sh/discovery" = var.cluster_name
  })
}
