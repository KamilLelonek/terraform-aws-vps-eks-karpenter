# Karpenter Helm Chart
resource "helm_release" "karpenter" {
  name       = "karpenter"
  repository = "oci://public.ecr.aws/karpenter"
  chart      = "karpenter"
  version    = var.karpenter_version
  namespace  = "karpenter"

  create_namespace = true

  values = [
    yamlencode({
      settings = {
        clusterName       = var.cluster_name
        interruptionQueue = var.karpenter_queue_name
      }
      serviceAccount = {
        annotations = {
          "eks.amazonaws.com/role-arn" = aws_iam_role.karpenter_controller.arn
        }
      }
    })
  ]

  depends_on = [module.eks]
}

# Karpenter NodePool for x86 instances
resource "kubectl_manifest" "karpenter_node_pool_x86" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.sh/v1beta1"
    kind       = "NodePool"
    metadata = {
      name = "x86-nodepool"
    }
    spec = {
      template = {
        metadata = {
          labels = {
            "karpenter.sh/nodepool"            = "x86-nodepool"
            "node.kubernetes.io/instance-type" = "x86"
          }
        }
        spec = {
          nodeClassRef = {
            apiVersion = "karpenter.k8s.aws/v1beta1"
            kind       = "EC2NodeClass"
            name       = "default"
          }
          requirements = [
            {
              key      = "kubernetes.io/arch"
              operator = "In"
              values   = ["amd64"]
            },
            {
              key      = "kubernetes.io/os"
              operator = "In"
              values   = ["linux"]
            },
            {
              key      = "karpenter.sh/capacity-type"
              operator = "In"
              values   = ["spot", "on-demand"]
            }
          ]
        }
      }
      limits = {
        cpu    = 1000
        memory = "1000Gi"
      }
      disruption = {
        consolidateAfter = "30s"
        consolidateWhen  = "Underutilized"
      }
    }
  })

  depends_on = [helm_release.karpenter]
}

# Karpenter NodePool for ARM64 instances
resource "kubectl_manifest" "karpenter_node_pool_arm64" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.sh/v1beta1"
    kind       = "NodePool"
    metadata = {
      name = "arm64-nodepool"
    }
    spec = {
      template = {
        metadata = {
          labels = {
            "karpenter.sh/nodepool"            = "arm64-nodepool"
            "node.kubernetes.io/instance-type" = "arm64"
          }
        }
        spec = {
          nodeClassRef = {
            apiVersion = "karpenter.k8s.aws/v1beta1"
            kind       = "EC2NodeClass"
            name       = "default"
          }
          requirements = [
            {
              key      = "kubernetes.io/arch"
              operator = "In"
              values   = ["arm64"]
            },
            {
              key      = "kubernetes.io/os"
              operator = "In"
              values   = ["linux"]
            },
            {
              key      = "karpenter.sh/capacity-type"
              operator = "In"
              values   = ["spot", "on-demand"]
            }
          ]
        }
      }
      limits = {
        cpu    = 1000
        memory = "1000Gi"
      }
      disruption = {
        consolidateAfter = "30s"
        consolidateWhen  = "Underutilized"
      }
    }
  })

  depends_on = [helm_release.karpenter]
}

# Karpenter EC2NodeClass
resource "kubectl_manifest" "karpenter_node_class" {
  yaml_body = yamlencode({
    apiVersion = "karpenter.k8s.aws/v1beta1"
    kind       = "EC2NodeClass"
    metadata = {
      name = "default"
    }
    spec = {
      amiFamily           = "AL2"
      instanceStorePolicy = "RAID0"
      subnetSelectorTerms = [
        {
          tags = {
            "karpenter.sh/discovery" = var.cluster_name
          }
        }
      ]
      securityGroupSelectorTerms = [
        {
          tags = {
            "kubernetes.io/cluster/${var.cluster_name}" = "owned"
          }
        }
      ]
      role = aws_iam_role.karpenter_node_instance_profile.name
      userData = base64encode(<<-EOT
        #!/bin/bash
        /etc/eks/bootstrap.sh ${var.cluster_name}
        /opt/aws/bin/cfn-signal -e $? --stack ${var.cluster_name} --resource KarpenterNodeInstanceProfile --region ${var.aws_region}
      EOT
      )
      tags = {
        "karpenter.sh/discovery" = var.cluster_name
      }
    }
  })

  depends_on = [helm_release.karpenter]
}
