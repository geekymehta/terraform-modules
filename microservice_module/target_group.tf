resource "aws_lb_target_group" "ecs_tg" {
  count                = var.disable_load_balancer ? 0 : 1
  name                 = local.service_name_short
  port                 = 80
  protocol             = "HTTP"
  vpc_id               = var.vpc_id
  deregistration_delay = 300

  load_balancing_algorithm_type = "least_outstanding_requests"

  health_check {
    path                = var.health_check_path
    interval            = 10
    timeout             = var.health_check_timeout
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  tags = {
    Name = local.service_name
  }
}
