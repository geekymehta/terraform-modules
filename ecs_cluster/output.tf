output "ecs_cluster_id" {
  value = aws_ecs_cluster.ecs_cluster.id
}

output "vpc_id" {
  value = aws_vpc.main.id
}

output "subnet_ids" {
  value = [for subnet in aws_subnet.all_azs_subnets : subnet.id]
}

output "alb_hostname" {
  value = aws_lb.ecs_alb.dns_name
}

output "cloudflare_cert_arn" {
  value = local.cloudflare_cert_arn
}

output "orgname_ai_cert_arn" {
  value = local.orgname_ai_cert_arn
}

output "alb_arn" {
  value = aws_lb.ecs_alb.arn
}

output "available_azs" {
  value = data.aws_availability_zones.available.names
}

output "domain_name" {
  value = local.domain_name
}

output "ecs_alarms_sns_topic_arn" {
  value = aws_sns_topic.ecs_alarms_sns_topic.arn
}

output "all_azs_subnets" {
  value = [
    for availability_zone, subnet in aws_subnet.all_azs_subnets : {
      id                = subnet.id
      availability_zone = subnet.availability_zone
    }
  ]
}

output "ecs_task_execution_role_arn" {
  value = aws_iam_role.ecs_task_execution_role.arn
}

output "ecs_alb_arn" {
  value = aws_lb.ecs_alb.arn
}

output "iam_instance_profile_name" {
  value = aws_iam_instance_profile.ecs_instance_profile.name
}

output "ecs_sg_id" {
  value = aws_security_group.ecs_sg.id
}

output "base_domain_name" {
  value = local.base_domain_name
}

output "websocket_server_routes" {
  value = ["/ws*", "/websocket*"] # Default websocket routes
}

output "chat_server_routes" {
  value = local.chat_server_routes
}

output "old_websocket_domain_name" {
  value = lookup(local.environment_settings[local.environment], "old_domain_name", "${local.environment}.ws.api.com")
}
