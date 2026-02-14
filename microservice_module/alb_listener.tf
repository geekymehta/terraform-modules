# HTTPS listener rule
resource "aws_lb_listener_rule" "https_listener_rule" {
  count        = var.disable_load_balancer ? 0 : 1
  listener_arn = data.aws_lb_listener.https_listener.arn
  priority     = var.alb_http_listener_rule_priority

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.ecs_tg[0].arn
  }

  # Use path_pattern condition if path_pattern is provided
  dynamic "condition" {
    for_each = length(var.path_pattern) > 0 ? [1] : []
    content {
      path_pattern {
        values = var.path_pattern
      }
    }
  }

  # Use host_header condition if host_header is provided
  dynamic "condition" {
    for_each = length(var.host_header) > 0 ? [1] : []
    content {
      host_header {
        values = var.host_header
      }
    }
  }
}

