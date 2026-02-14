output "target_group_arn" {
  description = "ARN of the target group for this microservice"
  value       = var.disable_load_balancer ? null : aws_lb_target_group.ecs_tg[0].arn
}

output "task_role_arn" {
  description = "ARN of the service-specific IAM task role"
  value       = aws_iam_role.task_role.arn
}

output "task_role_name" {
  description = "Name of the service-specific IAM task role"
  value       = aws_iam_role.task_role.name
}