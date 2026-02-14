output "ecs_cluster_id" {
  value = data.terraform_remote_state.platform.outputs.ecs_cluster_id
}

output "vpc_id" {
  value = data.terraform_remote_state.platform.outputs.vpc_id
}

output "subnet_ids" {
  value = data.terraform_remote_state.platform.outputs.all_azs_subnet_ids
}

output "alb_hostname" {
  value = data.terraform_remote_state.platform.outputs.alb_dns_name
}

output "available_azs" {
  value = data.terraform_remote_state.platform.outputs.available_azs
}

output "domain_name" {
  value = data.terraform_remote_state.platform.outputs.domain_name
}

output "all_azs_subnets" {
  value = data.terraform_remote_state.platform.outputs.all_azs_subnets
}

output "dynamodb_alarms_topic_arn" {
  value = module.aws_chatbot.dynamodb_alarms_topic_arn
}

output "combined_sns_topics" {
  value = module.aws_chatbot.combined_sns_topics
}
