resource "aws_ecs_service" "ecs_service" {
  name                  = local.service_name
  cluster               = data.aws_ecs_cluster.ecs_cluster.arn
  task_definition       = aws_ecs_task_definition.ecs_task.arn
  wait_for_steady_state = true

  capacity_provider_strategy {
    capacity_provider = aws_ecs_capacity_provider.ecs_capacity_provider.name
    weight            = 1
  }

  deployment_controller {
    type = "ECS"
  }

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  dynamic "load_balancer" {
    for_each = var.disable_load_balancer ? [] : [1]
    content {
      target_group_arn = aws_lb_target_group.ecs_tg[0].id
      container_name   = local.service_name
      container_port   = var.container_port
    }
  }

  ordered_placement_strategy {
    type  = "binpack"
    field = "memory"
  }

  deployment_minimum_healthy_percent = var.deployment_minimum_healthy_percent
  deployment_maximum_percent         = var.deployment_maximum_percent
  # health_check_grace_period_seconds is only valid when using a load balancer
  health_check_grace_period_seconds = var.disable_load_balancer ? null : 120

  lifecycle {
    ignore_changes = [
      desired_count, # Ignore changes to desired count to prevent drift
    ]
  }

  depends_on = [null_resource.add_capacity_provider]
}
