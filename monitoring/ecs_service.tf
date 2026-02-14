resource "aws_ecs_service" "prometheus_service" {
  name                  = local.service_name
  cluster               = data.aws_ecs_cluster.ecs_cluster.arn
  task_definition       = aws_ecs_task_definition.prometheus_task.arn
  desired_count         = var.desired_task_count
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

  # No load balancer - this is a monitoring service

  ordered_placement_strategy {
    type  = "binpack"
    field = "memory"
  }

  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  lifecycle {
    ignore_changes = [
      desired_count, # Ignore changes to desired count to prevent drift
    ]
  }

  depends_on = [null_resource.add_capacity_provider]
}

