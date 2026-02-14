# CloudWatch Alarms for Prometheus Monitoring Service

# Alarm for low running task count
resource "aws_cloudwatch_metric_alarm" "task_count_low" {
  count = var.enable_task_count_alarm ? 1 : 0

  alarm_name          = "${local.service_name}-task-count-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = "2"
  metric_name         = "RunningTaskCount"
  namespace           = "ECS/ContainerInsights"
  period              = "60"
  statistic           = "Average"
  threshold           = var.task_count_alarm_threshold
  alarm_description   = "This metric monitors the number of running tasks for ${local.service_name}"
  alarm_actions       = [var.ecs_alarms_sns_topic_arn]
  ok_actions          = [var.ecs_alarms_sns_topic_arn]

  dimensions = {
    ClusterName = local.ecs_cluster_name
    ServiceName = local.service_name
  }

  tags = {
    Name        = "${local.service_name}-task-count-low"
    Environment = local.environment
    ManagedBy   = "Terraform"
  }
}

