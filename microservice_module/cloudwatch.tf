# CW alarms for Service
## Memory Utilization Alarms
# send a notification if memory utilizations stays >= 90% for 10 minutes
resource "aws_cloudwatch_metric_alarm" "ecs_memory_high" {
  count               = local.node_env == "prod" ? 1 : 0
  alarm_name          = "${local.service_name}-high-memory"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 10
  metric_name         = "MemoryUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  threshold           = 90
  alarm_description   = "This metric monitors ECS memory utilization, and triggers when the average memory utilization of chat service is greater than 90% for 10 minutes persistently. It responds by sending out an alert to the subscribed SNS topic."
  dimensions = {
    ClusterName = local.ecs_cluster_name
    ServiceName = aws_ecs_service.ecs_service.name
  }
  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

# scale out 1 task if memory utilization goes beyond 80% for 2 minutes
resource "aws_cloudwatch_metric_alarm" "ecs_memory_high_80" {
  alarm_name          = "${local.service_name}-high-memory-80"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 2
  metric_name         = "MemoryUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "This metric monitors ECS memory utilization, and triggers when the average memory utilization of chat service goes beyond 80%. It responds by scaling out the ECS service by 1 tasks."
  dimensions = {
    ClusterName = local.ecs_cluster_name
    ServiceName = aws_ecs_service.ecs_service.name
  }
  alarm_actions = [aws_appautoscaling_policy.ecs_memory_step_scale_out_1.arn]
}

# scale out 2 tasks if memory utilization goes beyond 90% for 2 minutes
resource "aws_cloudwatch_metric_alarm" "ecs_memory_high_90" {
  alarm_name          = "${local.service_name}-high-memory-90"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 2
  metric_name         = "MemoryUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  threshold           = 90
  alarm_description   = "This metric monitors ECS memory utilization, and triggers when the average memory utilization of chat service goes beyond 90%. It responds by scaling out the ECS service by 2 tasks."
  dimensions = {
    ClusterName = local.ecs_cluster_name
    ServiceName = aws_ecs_service.ecs_service.name
  }
  alarm_actions = [aws_appautoscaling_policy.ecs_memory_step_scale_out_2.arn]
}

## CPU Utilization Alarms
# send a notification if CPU utilizations stays >= 90% for 10 minutes
resource "aws_cloudwatch_metric_alarm" "ecs_cpu_high" {
  count               = local.node_env == "prod" ? 1 : 0
  alarm_name          = "${local.service_name}-high-cpu"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 10
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  threshold           = 90
  alarm_description   = "This metric monitors ECS CPU utilization, and triggers when the average CPU utilization is greater than 90% for 10 minutes persistently. "
  dimensions = {
    ClusterName = local.ecs_cluster_name
    ServiceName = aws_ecs_service.ecs_service.name
  }
  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

# scale out 1 task if CPU utilization goes beyond 70% for 1 minutes
resource "aws_cloudwatch_metric_alarm" "ecs_cpu_high_70" {
  alarm_name          = "${local.service_name}-high-cpu-70"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  threshold           = 70
  alarm_description   = "This metric monitors ECS CPU utilization, and triggers when the average CPU utilization of chat service goes beyond 70%. It responds by scaling out the ECS service by 1 tasks."
  dimensions = {
    ClusterName = local.ecs_cluster_name
    ServiceName = aws_ecs_service.ecs_service.name
  }
  alarm_actions = [aws_appautoscaling_policy.ecs_cpu_step_scale_out_1.arn]
}

resource "aws_cloudwatch_metric_alarm" "ecs_cpu_high_90" {
  alarm_name          = "${local.service_name}-high-cpu-90"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 60
  statistic           = "Average"
  threshold           = 90
  alarm_description   = "This metric monitors ECS CPU utilization, and triggers when the average CPU utilization of chat service goes beyond 90%. It responds by scaling out the ECS service by 2 tasks."
  dimensions = {
    ClusterName = local.ecs_cluster_name
    ServiceName = aws_ecs_service.ecs_service.name
  }
  alarm_actions = [aws_appautoscaling_policy.ecs_cpu_step_scale_out_2.arn]
}

## Task Count Alarms
# send a notification if task count goes below threshold for 2 minutes
resource "aws_cloudwatch_metric_alarm" "ecs_task_count_low" {
  count               = var.enable_task_count_alarm ? 1 : 0
  alarm_name          = "${local.service_name}-task-count-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 2
  metric_name         = "RunningTaskCount"
  namespace           = "ECS/ContainerInsights"
  period              = 60
  statistic           = "Average"
  threshold           = var.task_count_alarm_threshold
  alarm_description   = "This metric monitors the number of running tasks in the ECS service, and triggers when the number of running tasks is less than ${var.task_count_alarm_threshold} for 2 minutes persistently. It responds by sending out an alert to the subscribed SNS topic."
  dimensions = {
    ClusterName = local.ecs_cluster_name
    ServiceName = aws_ecs_service.ecs_service.name
  }
  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

# send a notification if task count exceeds threshold for 10 minutes
resource "aws_cloudwatch_metric_alarm" "ecs_task_count_high" {
  count               = var.enable_max_task_count_alarm ? 1 : 0
  alarm_name          = "${local.service_name}-task-count-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 10
  metric_name         = "RunningTaskCount"
  namespace           = "ECS/ContainerInsights"
  period              = 60
  statistic           = "Average"
  threshold           = var.max_running_tasks_threshold
  alarm_description   = "This metric monitors the number of running tasks in the ECS service, and triggers when the number of running tasks exceeds ${var.max_running_tasks_threshold} for 10 minutes persistently. It responds by sending out an alert to the subscribed SNS topic."
  dimensions = {
    ClusterName = local.ecs_cluster_name
    ServiceName = aws_ecs_service.ecs_service.name
  }
  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

## Target Group Health Alarms
# Alert when there are no healthy targets in the target group
resource "aws_cloudwatch_metric_alarm" "target_group_no_healthy_targets" {
  count               = var.disable_load_balancer ? 0 : 1
  alarm_name          = "${local.service_name}-no-healthy-targets"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = local.node_env == "prod" ? 1 : 15
  metric_name         = "HealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Average"
  threshold           = 1
  alarm_description   = "This metric monitors the number of healthy targets in the target group, and triggers when there are no healthy targets. This indicates the service is completely down."
  dimensions = {
    TargetGroup  = aws_lb_target_group.ecs_tg[0].arn_suffix
    LoadBalancer = data.aws_lb.alb.arn_suffix
  }
  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

## HTTP Error Rate Alarms (Prod Only)
# Alert on high 5xx error rate (>10% of requests)
resource "aws_cloudwatch_metric_alarm" "high_5xx_error_rate" {
  count               = local.node_env == "prod" && !var.disable_load_balancer ? 1 : 0
  alarm_name          = "${local.service_name}-high-5xx-error-rate"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  threshold           = 10
  treat_missing_data  = "notBreaching"
  alarm_description   = "This metric monitors HTTP 5xx error rate for ${local.service_name}. Triggers when 5xx errors exceed 10% of total requests for 2 consecutive minutes, indicating server-side errors that require immediate attention."

  metric_query {
    id          = "error_rate"
    expression  = "(m1 / m2) * 100"
    label       = "5xx Error Rate"
    return_data = true
  }

  metric_query {
    id = "m1"
    metric {
      metric_name = "HTTPCode_Target_5XX_Count"
      namespace   = "AWS/ApplicationELB"
      period      = 60
      stat        = "Sum"
      dimensions = {
        TargetGroup  = aws_lb_target_group.ecs_tg[0].arn_suffix
        LoadBalancer = data.aws_lb.alb.arn_suffix
      }
    }
  }

  metric_query {
    id = "m2"
    metric {
      metric_name = "RequestCount"
      namespace   = "AWS/ApplicationELB"
      period      = 60
      stat        = "Sum"
      dimensions = {
        TargetGroup  = aws_lb_target_group.ecs_tg[0].arn_suffix
        LoadBalancer = data.aws_lb.alb.arn_suffix
      }
    }
  }

  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

# Alert on high absolute count of 5xx errors (>500 errors in 5 minutes)
resource "aws_cloudwatch_metric_alarm" "high_5xx_error_count" {
  count               = local.node_env == "prod" && !var.disable_load_balancer ? 1 : 0
  alarm_name          = "${local.service_name}-high-5xx-error-count"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 3
  datapoints_to_alarm = 2
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 300
  statistic           = "Sum"
  threshold           = var.high_5xx_error_count_threshold
  treat_missing_data  = "notBreaching"
  alarm_description   = "This metric monitors absolute count of HTTP 5xx errors for ${local.service_name}. Triggers when more than 500 5xx errors occur within a 5-minute period for 2 out of 3 datapoints (15 minutes window), indicating a potential service outage or critical issue."
  dimensions = {
    TargetGroup  = aws_lb_target_group.ecs_tg[0].arn_suffix
    LoadBalancer = data.aws_lb.alb.arn_suffix
  }
  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

## Traffic Anomaly Alarms (Prod Only)
# Alert on severe traffic drop using anomaly detection
resource "aws_cloudwatch_metric_alarm" "severe_traffic_drop_anomaly" {
  count               = local.node_env == "prod" && !var.disable_load_balancer ? 1 : 0
  alarm_name          = "${local.service_name}-severe-traffic-drop-anomaly"
  comparison_operator = "LessThanLowerThreshold"
  evaluation_periods  = 10
  datapoints_to_alarm = 10
  threshold_metric_id = "anomaly_detection"
  treat_missing_data  = "notBreaching"
  alarm_description   = "This metric uses anomaly detection to monitor request count for ${local.service_name}. Triggers when traffic drops significantly below the expected pattern for 10 consecutive evaluation periods, indicating a potential service disruption or upstream issue."

  metric_query {
    id          = "request_count"
    return_data = true
    metric {
      metric_name = "RequestCount"
      namespace   = "AWS/ApplicationELB"
      period      = 300
      stat        = "Sum"
      dimensions = {
        TargetGroup  = aws_lb_target_group.ecs_tg[0].arn_suffix
        LoadBalancer = data.aws_lb.alb.arn_suffix
      }
    }
  }

  metric_query {
    id          = "anomaly_detection"
    expression  = "ANOMALY_DETECTION_BAND(request_count, ${var.severe_traffic_drop_anomaly_band})"
    label       = "Request Count (expected)"
    return_data = true
  }

  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

# Alert on severe traffic drop based on percentage decrease
resource "aws_cloudwatch_metric_alarm" "severe_traffic_drop_threshold" {
  count               = local.node_env == "prod" && !var.disable_load_balancer ? 1 : 0
  alarm_name          = "${local.service_name}-severe-traffic-drop-threshold"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  threshold           = var.severe_traffic_drop_threshold
  treat_missing_data  = "notBreaching"
  alarm_description   = "This metric monitors request count for ${local.service_name} using a rate of change approach. Triggers when traffic drops below a threshold of ${var.severe_traffic_drop_threshold} over 5 minutes for 1 consecutive periods, indicating a severe traffic drop that may signal service degradation."

  metric_query {
    id          = "current_traffic"
    return_data = true
    metric {
      metric_name = "RequestCount"
      namespace   = "AWS/ApplicationELB"
      period      = 300
      stat        = "Sum"
      dimensions = {
        TargetGroup  = aws_lb_target_group.ecs_tg[0].arn_suffix
        LoadBalancer = data.aws_lb.alb.arn_suffix
      }
    }
  }

  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

## Response Time Alarms (Chat Service Only - Prod)
# Alert on high response time (>15s average for 5 minutes)
resource "aws_cloudwatch_metric_alarm" "high_response_time" {
  count               = local.node_env == "prod" && strcontains(local.service_name, "appname-chat-server") && !var.disable_load_balancer ? 1 : 0
  alarm_name          = "${local.service_name}-high-response-time"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 5
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Average"
  threshold           = 15
  treat_missing_data  = "notBreaching"
  alarm_description   = "This metric monitors response time for ${local.service_name}. Triggers when average response time exceeds 15 seconds for more than 5 consecutive minutes (normal baseline is 3-6s). This indicates potential service degradation that requires immediate investigation."
  dimensions = {
    TargetGroup  = aws_lb_target_group.ecs_tg[0].arn_suffix
    LoadBalancer = data.aws_lb.alb.arn_suffix
  }
  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

## Unhealthy Tasks Alarms (Chat Service Only - Prod)
# Alert when unhealthy task count exceeds threshold
resource "aws_cloudwatch_metric_alarm" "high_unhealthy_task_count" {
  count               = local.node_env == "prod" && strcontains(local.service_name, "appname-chat-server") && !var.disable_load_balancer ? 1 : 0
  alarm_name          = "${local.service_name}-high-unhealthy-tasks"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Average"
  threshold           = 3
  treat_missing_data  = "notBreaching"
  alarm_description   = "This metric monitors unhealthy ECS tasks in ${local.service_name}. Triggers when more than 3 tasks are unhealthy for 2 consecutive minutes, indicating potential task health issues that require immediate attention to prevent service degradation."
  dimensions = {
    TargetGroup  = aws_lb_target_group.ecs_tg[0].arn_suffix
    LoadBalancer = data.aws_lb.alb.arn_suffix
  }
  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

## Auto Scaling Group Capacity Alarm
# Alert when ASG capacity usage exceeds threshold percentage
resource "aws_cloudwatch_metric_alarm" "asg_capacity_high" {
  count               = var.enable_asg_capacity_alarm ? 1 : 0
  alarm_name          = "${local.service_name}-asg-capacity-high"
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 3
  threshold           = var.asg_capacity_alarm_threshold
  treat_missing_data  = "notBreaching"
  alarm_description   = "This metric monitors Auto Scaling Group capacity usage for ${local.service_name}. Triggers when the percentage of current capacity compared to max capacity is >= ${var.asg_capacity_alarm_threshold}% for 3 consecutive minutes, indicating the service is approaching its scaling limits."

  metric_query {
    id          = "capacity_percentage"
    expression  = "(m1 / m2) * 100"
    label       = "ASG Capacity Usage %"
    return_data = true
  }

  metric_query {
    id = "m1"
    metric {
      metric_name = "GroupDesiredCapacity"
      namespace   = "AWS/AutoScaling"
      period      = 60
      stat        = "Average"
      dimensions = {
        AutoScalingGroupName = aws_autoscaling_group.ecs_asg.name
      }
    }
  }

  metric_query {
    id = "m2"
    metric {
      metric_name = "GroupMaxSize"
      namespace   = "AWS/AutoScaling"
      period      = 60
      stat        = "Average"
      dimensions = {
        AutoScalingGroupName = aws_autoscaling_group.ecs_asg.name
      }
    }
  }

  alarm_actions = [var.ecs_alarms_sns_topic_arn]
}

