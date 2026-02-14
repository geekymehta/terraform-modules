# IAM policy for Prometheus agent to write to Amazon Managed Prometheus (AMP)

data "aws_iam_policy_document" "amp_remote_write" {
  statement {
    sid    = "AMPRemoteWrite"
    effect = "Allow"
    actions = [
      "aps:RemoteWrite",
      "aps:QueryMetrics",
      "aps:GetSeries",
      "aps:GetLabels",
      "aps:GetMetricMetadata"
    ]
    resources = [
      "arn:aws:aps:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:workspace/${var.amp_workspace_id}"
    ]
  }
}

resource "aws_iam_policy" "amp_remote_write" {
  name        = "${local.service_name}-amp-remote-write"
  description = "Allow Prometheus agent to write metrics to Amazon Managed Prometheus"
  policy      = data.aws_iam_policy_document.amp_remote_write.json

  tags = {
    Name        = "${local.service_name}-amp-remote-write"
    Environment = local.environment
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_role_policy_attachment" "amp_remote_write" {
  role       = split("/", var.ecs_task_execution_role_arn)[1]
  policy_arn = aws_iam_policy.amp_remote_write.arn
}

