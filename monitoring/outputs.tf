output "service_name" {
  description = "The name of the ECS service"
  value       = aws_ecs_service.prometheus_service.name
}

output "service_arn" {
  description = "The ARN of the ECS service"
  value       = aws_ecs_service.prometheus_service.id
}

output "capacity_provider_name" {
  description = "The name of the ECS capacity provider"
  value       = aws_ecs_capacity_provider.ecs_capacity_provider.name
}

output "autoscaling_group_name" {
  description = "The name of the autoscaling group"
  value       = aws_autoscaling_group.ecs_asg.name
}

