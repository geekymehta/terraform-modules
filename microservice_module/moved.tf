# Moved blocks to handle resource address changes when adding count conditionals
# These allow Terraform to understand that resources have been intentionally moved
# from non-indexed to indexed addresses, enabling targeted deployments.

# Target group moved from non-indexed to indexed when disable_load_balancer was added
moved {
  from = aws_lb_target_group.ecs_tg
  to   = aws_lb_target_group.ecs_tg[0]
}

# HTTPS listener rule moved from non-indexed to indexed when disable_load_balancer was added
moved {
  from = aws_lb_listener_rule.https_listener_rule
  to   = aws_lb_listener_rule.https_listener_rule[0]
}

# CloudWatch alarm moved from non-indexed to indexed when disable_load_balancer condition was added
moved {
  from = aws_cloudwatch_metric_alarm.target_group_no_healthy_targets
  to   = aws_cloudwatch_metric_alarm.target_group_no_healthy_targets[0]
}
