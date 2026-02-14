locals {
  # AMP remote_write endpoint (SigV4) for this region/workspace
  amp_remote_write_endpoint = "https://aps-workspaces.${data.aws_region.current.name}.amazonaws.com/workspaces/${var.amp_workspace_id}/api/v1/remote_write"

  # Prometheus agent configuration (matches repo pattern in monitoring/templates/prometheus-agent.yml.tpl)
  # NOTE: tasks run in bridge mode. Containers don't share loopback, so we scrape the app via docker `links`
  # and target `app:${var.container_port}` (see task definition links).
  prometheus_agent_config = yamlencode({
    global = {
      # Dev-friendly default: lower overhead than 15s.
      scrape_interval = "30s"
      external_labels = {
        environment = local.environment
        service     = local.service_name
      }
    }
    remote_write = [
      {
        url = local.amp_remote_write_endpoint
        sigv4 = {
          region = data.aws_region.current.name
        }
      }
    ]
    scrape_configs = [
      {
        job_name     = "chat"
        metrics_path = "/metrics"
        static_configs = [
          {
            targets = ["app:${var.container_port}"]
          }
        ]
        relabel_configs = [
          {
            target_label = "instance"
            replacement  = "__P8S_INSTANCE__"
          },
          {
            target_label = "service_instance"
            replacement  = "app:${var.container_port}"
          }
        ]
      },
      {
        job_name = "prometheus_agent"
        static_configs = [
          {
            targets = ["localhost:9090"]
          }
        ]
      }
    ]
  })
}

data "aws_iam_policy_document" "amp_remote_write" {
  count = local.enable_amp_metrics_sidecar ? 1 : 0

  statement {
    sid     = "AMPRemoteWrite"
    effect  = "Allow"
    actions = ["aps:RemoteWrite"]
    resources = [
      "arn:aws:aps:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:workspace/${var.amp_workspace_id}"
    ]
  }
}

resource "aws_iam_policy" "amp_remote_write" {
  count       = local.enable_amp_metrics_sidecar ? 1 : 0
  name        = "${local.service_name}-amp-remote-write"
  description = "Allow ${local.service_name} task role (Prometheus agent sidecar) to remote_write metrics to AMP"
  policy      = data.aws_iam_policy_document.amp_remote_write[0].json

  tags = {
    Name        = "${local.service_name}-amp-remote-write"
    Environment = local.environment
    ManagedBy   = "Terraform"
  }
}

resource "aws_iam_role_policy_attachment" "task_role_amp_remote_write" {
  count      = local.enable_amp_metrics_sidecar ? 1 : 0
  role       = aws_iam_role.task_role.name
  policy_arn = aws_iam_policy.amp_remote_write[0].arn
}
