# ============================================================================
# VPC MODULE - Centralized network infrastructure
# ============================================================================
module "vpc" {
  source = "./vpc"

  service_name_prefix  = var.service_name_prefix
  vpc_cidr             = var.vpc_cidr
  az_count             = var.az_count
  enable_nat_gateway   = var.enable_nat_gateway
  single_nat_gateway   = var.single_nat_gateway
  enable_vpc_flow_logs = var.enable_vpc_flow_logs
  enable_vpc_endpoints = var.enable_vpc_endpoints
}

# ============================================================================
# BACKEND MODULE - Terraform state management
# ============================================================================
module "backend" {
  source              = "./backend"
  service_name_prefix = var.service_name_prefix
}

# DYNAMICALLY CREATE ALL MICROSERVICES FROM THE YAML FILE
module "microservices" {
  source = "./microservice_module"

  # Iterate over each service defined in the services.yml file
  for_each = local.merged_microservices

  # --- Common Parameters (same for all services) ---
  ecs_cluster_name_prefix = var.service_name_prefix

  # --- Common Parameters (same for all services) ---
  axiom_token                 = local.secrets["axiom-token"]
  axiom_domain                = var.axiom_domain
  secrets_manager_arn         = data.aws_secretsmanager_secret.secrets_metadate.arn
  vpc_id                      = data.terraform_remote_state.platform.outputs.vpc_id
  all_azs_subnets             = data.terraform_remote_state.platform.outputs.all_azs_subnets
  ecs_task_execution_role_arn = data.terraform_remote_state.platform.outputs.ecs_task_execution_role_arn
  ecs_alb_arn                 = data.terraform_remote_state.platform.outputs.alb_arn
  iam_instance_profile_name   = data.terraform_remote_state.platform.outputs.iam_instance_profile_name
  ecs_sg_id                   = data.terraform_remote_state.platform.outputs.ecs_sg_id
  ecs_alarms_sns_topic_arn    = data.terraform_remote_state.platform.outputs.ecs_alarms_sns_topic_arn
  alb_hostname                = data.terraform_remote_state.platform.outputs.alb_dns_name
  environment_domain_name     = data.terraform_remote_state.platform.outputs.domain_name

  # --- Service-Specific Parameters (from the YAML file) ---
  image_repository_url               = lookup(local.service_image_repository_urls, each.key, data.aws_ecr_repository.main.repository_url)
  image_tag                          = lookup(local.service_image_tags, each.key, "")
  service_name_prefix                = each.value.service_name_prefix
  alb_http_listener_rule_priority    = lookup(each.value, "alb_http_listener_rule_priority", -1)
  max_service_capacity               = each.value.max_service_capacity
  min_service_capacity               = each.value.min_service_capacity
  task_cpu                           = each.value.task_cpu
  task_memory                        = each.value.task_memory
  ecs_instance_max_capacity          = each.value.ecs_instance_max_capacity
  ecs_instance_min_capacity          = each.value.ecs_instance_min_capacity
  health_check_path                  = lookup(each.value, "health_check_path", "/health")
  health_check_timeout               = lookup(each.value, "health_check_timeout", 2)
  path_pattern                       = lookup(each.value, "path_pattern", [])
  host_header                        = lookup(each.value, "host_header", [])
  instance_type                      = each.value.instance_type
  enable_task_count_alarm            = lookup(each.value, "enable_task_count_alarm", false)
  task_count_alarm_threshold         = lookup(each.value, "task_count_alarm_threshold", 1)
  enable_max_task_count_alarm        = lookup(each.value, "enable_max_task_count_alarm", false)
  max_running_tasks_threshold        = lookup(each.value, "max_running_tasks_threshold", 50)
  enable_asg_capacity_alarm          = lookup(each.value, "enable_asg_capacity_alarm", false)
  asg_capacity_alarm_threshold       = lookup(each.value, "asg_capacity_alarm_threshold", 90)
  container_port                     = lookup(each.value, "container_port", 3080)
  environment_variables              = lookup(each.value, "environment_variables", {})
  secret_environment_variables       = lookup(each.value, "secret_environment_variables", {})
  secrets_manager_secret_arn         = data.aws_secretsmanager_secret.secrets_metadate.arn
  create_cloudflare_dns_records      = each.key == "orgname_platform" || each.key == "embedding"
  create_acm_certificates            = lookup(each.value, "create_acm_certificates", false)
  enable_container_healthcheck       = lookup(each.value, "enable_container_healthcheck", false)
  container_healthcheck_command      = lookup(each.value, "container_healthcheck_command", [])
  container_healthcheck_interval     = lookup(each.value, "container_healthcheck_interval", 30)
  container_healthcheck_timeout      = lookup(each.value, "container_healthcheck_timeout", 5)
  container_healthcheck_retries      = lookup(each.value, "container_healthcheck_retries", 3)
  container_healthcheck_start_period = lookup(each.value, "container_healthcheck_start_period", 60)
  disable_load_balancer              = lookup(each.value, "disable_load_balancer", false)
  log_router_enabled                 = lookup(each.value, "log_router_enabled", lookup(lookup(each.value, "log_router", {}), "enabled", false))
  log_router_cpu                     = lookup(each.value, "log_router_cpu", lookup(lookup(each.value, "log_router", {}), "cpu", 128))
  log_router_memory                  = lookup(each.value, "log_router_memory", lookup(lookup(each.value, "log_router", {}), "memory", 256))
  cpu_target_value                   = lookup(each.value, "cpu_target_value", 70)
  scale_in_cooldown                  = lookup(each.value, "scale_in_cooldown", 60)
  severe_traffic_drop_threshold      = lookup(each.value, "severe_traffic_drop_threshold", 100)
  severe_traffic_drop_anomaly_band   = lookup(each.value, "severe_traffic_drop_anomaly_band", 4)
  custom_iam_policy_file_name        = lookup(each.value, "custom_iam_policy_file_name", "")
  managed_policy_arns                = lookup(each.value, "managed_policy_arns", [])
  high_5xx_error_count_threshold     = lookup(each.value, "high_5xx_error_count_threshold", 20)

  enable_amp_metrics_sidecar = lookup(each.value, "enable_amp_metrics_sidecar", false)
  amp_workspace_id           = var.amp_workspace_id_override != "" ? var.amp_workspace_id_override : (terraform.workspace == "prod" ? module.amp[0].workspace_id : "")

  prometheus_agent_cpu    = lookup(each.value, "prometheus_agent_cpu", 128)
  prometheus_agent_memory = lookup(each.value, "prometheus_agent_memory", 256)

  # Optional deployment rollout tuning (for singleton services like kinesis_consumer)
  deployment_minimum_healthy_percent = lookup(each.value, "deployment_minimum_healthy_percent", 100)
  deployment_maximum_percent         = lookup(each.value, "deployment_maximum_percent", 200)
}

module "aws_chatbot" {
  source                   = "./aws_chatbot"
  service_name_prefix      = var.service_name_prefix
  ecs_alarms_sns_topic_arn = data.terraform_remote_state.platform.outputs.ecs_alarms_sns_topic_arn
}

module "github_oidc" {
  source      = "./github_oidc"
  github_repo = var.github_repo
  environment = var.node_env[terraform.workspace]
}

# Amazon Managed Prometheus (AMP) - Only in Production
module "amp" {
  count  = terraform.workspace == "prod" ? 1 : 0
  source = "./amp"

  service_name_prefix = var.service_name_prefix
}

# Monitoring Services - Generic module for Prometheus-based monitoring
# Currently configured for: Typesense Cloud

module "monitoring" {
  count  = contains(keys(local.monitoring_typesense_config), terraform.workspace) && lookup(local.monitoring_typesense_config[terraform.workspace], "enabled", false) && terraform.workspace == "prod" ? 1 : 0
  source = "./monitoring"

  service_name_prefix     = "monitoring"
  ecs_cluster_name_prefix = var.service_name_prefix

  # Exporter image from Terraform variable
  exporter_image = var.typesense_exporter_image

  # Typesense configuration from YAML
  typesense_hosts               = lookup(local.monitoring_typesense_config[terraform.workspace], "typesense_hosts", [])
  typesense_host                = lookup(local.monitoring_typesense_config[terraform.workspace], "typesense_host", "")
  typesense_port                = lookup(local.monitoring_typesense_config[terraform.workspace], "typesense_port", lookup(local.monitoring_typesense_advanced, "typesense_port", "443"))
  typesense_protocol            = lookup(local.monitoring_typesense_config[terraform.workspace], "typesense_protocol", lookup(local.monitoring_typesense_advanced, "typesense_protocol", "https"))
  typesense_api_key_secret_name = lookup(local.monitoring_typesense_config[terraform.workspace], "typesense_api_key_secret_name", "TYPESENSE_API_KEY")

  # AMP configuration
  amp_workspace_id = module.amp[0].workspace_id

  # Shared infrastructure (from platform stack)
  vpc_id                      = data.terraform_remote_state.platform.outputs.vpc_id
  all_azs_subnets             = data.terraform_remote_state.platform.outputs.all_azs_subnets
  ecs_task_execution_role_arn = data.terraform_remote_state.platform.outputs.ecs_task_execution_role_arn
  iam_instance_profile_name   = data.terraform_remote_state.platform.outputs.iam_instance_profile_name
  ecs_sg_id                   = data.terraform_remote_state.platform.outputs.ecs_sg_id
  ecs_alarms_sns_topic_arn    = data.terraform_remote_state.platform.outputs.ecs_alarms_sns_topic_arn
  secrets_manager_secret_arn  = data.aws_secretsmanager_secret.secrets_metadate.arn

  # Environment-specific configuration
  desired_task_count         = lookup(local.monitoring_typesense_config[terraform.workspace], "desired_task_count", 1)
  enable_task_count_alarm    = lookup(local.monitoring_typesense_config[terraform.workspace], "enable_task_count_alarm", false)
  task_count_alarm_threshold = lookup(local.monitoring_typesense_config[terraform.workspace], "task_count_alarm_threshold", 1)

  # Advanced configuration with defaults
  task_cpu                = lookup(local.monitoring_typesense_advanced, "task_cpu", 512)
  task_memory             = lookup(local.monitoring_typesense_advanced, "task_memory", 1024)
  instance_type           = lookup(local.monitoring_typesense_advanced, "instance_type", "t4g.micro")
  exporter_cpu            = lookup(local.monitoring_typesense_advanced, "exporter_cpu", 256)
  exporter_memory         = lookup(local.monitoring_typesense_advanced, "exporter_memory", 512)
  prometheus_agent_cpu    = lookup(local.monitoring_typesense_advanced, "prometheus_agent_cpu", 256)
  prometheus_agent_memory = lookup(local.monitoring_typesense_advanced, "prometheus_agent_memory", 512)
  scrape_interval         = lookup(local.monitoring_typesense_advanced, "scrape_interval", "30s")
  remote_write_interval   = lookup(local.monitoring_typesense_advanced, "remote_write_interval", "30s")
  exporter_port           = lookup(local.monitoring_typesense_advanced, "exporter_port", 8888)

  depends_on = [module.amp]
}

