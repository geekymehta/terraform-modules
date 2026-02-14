resource "aws_appautoscaling_target" "ecs_target" {
  max_capacity       = local.max_service_capacity # Define maximum task count
  min_capacity       = local.min_service_capacity # Define minimum task count
  resource_id        = "service/${local.ecs_cluster_name}/${aws_ecs_service.ecs_service.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

resource "aws_appautoscaling_policy" "ecs_cpu_scaling_policy" {
  name               = "${local.service_name}-cpu-scaling-policy"
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  policy_type        = "TargetTrackingScaling"

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }

    target_value       = var.cpu_target_value  # Scale to maintain target CPU utilization
    scale_in_cooldown  = var.scale_in_cooldown # Cooldown period after scale-in (in seconds)
    scale_out_cooldown = 60                    # Cooldown period after scale-out (in seconds)
  }
}

resource "aws_appautoscaling_policy" "ecs_memory_scaling_policy" {
  name               = "${local.service_name}-memory-scaling-policy"
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  policy_type        = "TargetTrackingScaling"

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageMemoryUtilization"
    }

    target_value       = 80 # Scale to maintain 80% average memory utilization
    scale_in_cooldown  = 60 # Cooldown period after scale-in (in seconds)
    scale_out_cooldown = 60 # Cooldown period after scale-out (in seconds)
  }
}

resource "aws_appautoscaling_policy" "ecs_cpu_step_scale_out_1" {
  # Scale out 1 tasks when CPU utilization is greater than 70%
  name               = "${local.service_name}-cpu-step-scale-out-1-task"
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  policy_type        = "StepScaling"

  step_scaling_policy_configuration {
    adjustment_type         = "ChangeInCapacity"
    metric_aggregation_type = "Average"
    cooldown                = 60

    step_adjustment {
      metric_interval_lower_bound = 0 # offset from the alarm threshold
      scaling_adjustment          = 1 # Scale out by 1 task
    }
  }
}

resource "aws_appautoscaling_policy" "ecs_cpu_step_scale_out_2" {
  # Scale out 2 tasks when CPU utilization is greater than 90%
  name               = "${local.service_name}-cpu-step-scale-out-2-tasks"
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  policy_type        = "StepScaling"

  step_scaling_policy_configuration {
    adjustment_type         = "ChangeInCapacity"
    metric_aggregation_type = "Average"
    cooldown                = 60

    step_adjustment {
      metric_interval_lower_bound = 0 # offset from the alarm threshold
      scaling_adjustment          = 2 # Scale out by 2 tasks
    }
  }
}

resource "aws_appautoscaling_policy" "ecs_memory_step_scale_out_1" {
  # Scale out 1 tasks when memory utilization is greater than 80%
  name               = "${local.service_name}-memory-step-scale-out-1-task"
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  policy_type        = "StepScaling"

  step_scaling_policy_configuration {
    adjustment_type         = "ChangeInCapacity"
    metric_aggregation_type = "Average"
    cooldown                = 60

    step_adjustment {
      metric_interval_lower_bound = 0
      scaling_adjustment          = 1
    }
  }
}

resource "aws_appautoscaling_policy" "ecs_memory_step_scale_out_2" {
  # Scale out 2 tasks when memory utilization is greater than 90%
  name               = "${local.service_name}-memory-step-scale-out-2-tasks"
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  policy_type        = "StepScaling"

  step_scaling_policy_configuration {
    adjustment_type         = "ChangeInCapacity"
    metric_aggregation_type = "Average"
    cooldown                = 60

    step_adjustment {
      metric_interval_lower_bound = 0
      scaling_adjustment          = 2
    }
  }
}
