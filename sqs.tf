# SQS Queue for Karpenter spot interruption handling
# This queue receives notifications when AWS needs to reclaim spot instances
# Karpenter listens to this queue to gracefully drain pods before termination
resource "aws_sqs_queue" "karpenter_interruption" {
  name = var.karpenter_queue_name

  message_retention_seconds  = 300
  visibility_timeout_seconds = 30

  tags = local.karpenter_tags
}

# SQS Queue Policy to allow EventBridge to send messages
resource "aws_sqs_queue_policy" "karpenter_interruption" {
  queue_url = aws_sqs_queue.karpenter_interruption.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Service = "events.amazonaws.com"
        }
        Action   = "sqs:SendMessage"
        Resource = aws_sqs_queue.karpenter_interruption.arn
        Condition = {
          ArnEquals = {
            "aws:SourceArn" = aws_eventbridge_rule.karpenter_spot_interruption.arn
          }
        }
      }
    ]
  })
}

# EventBridge rule to capture spot instance interruption events
resource "aws_cloudwatch_event_rule" "karpenter_spot_interruption" {
  name        = "${var.cluster_name}-karpenter-spot-interruption"
  description = "Capture spot instance interruption events for Karpenter"

  event_pattern = jsonencode({
    source      = ["aws.ec2"]
    detail-type = ["EC2 Spot Instance Interruption Warning"]
  })

  tags = local.karpenter_tags
}

# EventBridge target to send events to SQS
resource "aws_cloudwatch_event_target" "karpenter_spot_interruption" {
  rule      = aws_cloudwatch_event_rule.karpenter_spot_interruption.name
  target_id = "KarpenterSpotInterruptionQueue"
  arn       = aws_sqs_queue.karpenter_interruption.arn
}
