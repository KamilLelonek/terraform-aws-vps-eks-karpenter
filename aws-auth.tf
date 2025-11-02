resource "kubernetes_config_map_v1_data" "aws_auth" {
  metadata {
    name      = "aws-auth"
    namespace = "kube-system"
  }

  data = {
    mapRoles = yamlencode([
      {
        rolearn  = aws_iam_role.karpenter_node_instance_profile.arn
        username = "system:node:{{EC2PrivateDNSName}}"
        groups   = ["system:bootstrappers", "system:nodes"]
      }
    ])
    mapUsers = var.aws_auth_users != [] ? yamlencode(var.aws_auth_users) : yamlencode([])
  }

  force = true

  depends_on = [module.eks]
}

