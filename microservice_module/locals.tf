locals {
  environment = terraform.workspace

  use_current_image = var.image_tag == ""
  image_tag = local.use_current_image ? try(
    split(":",
    data.aws_ecs_container_definition.container[0].image)[1],
    null
  ) : var.image_tag


  ecs_cluster_name                = "${var.ecs_cluster_name_prefix}-${local.environment}"
  service_name                    = "${var.service_name_prefix}-${local.environment}"
  service_name_short              = length(local.service_name) > 32 ? substr(local.service_name, 0, 32) : local.service_name
  max_service_capacity            = var.max_service_capacity
  min_service_capacity            = var.min_service_capacity
  task_cpu                        = var.task_cpu
  task_memory                     = var.task_memory
  enable_amp_metrics_sidecar      = var.enable_amp_metrics_sidecar && var.amp_workspace_id != ""
  total_task_cpu                  = var.task_cpu + (var.log_router_enabled ? var.log_router_cpu : 0) + (local.enable_amp_metrics_sidecar ? var.prometheus_agent_cpu : 0)
  total_task_memory               = var.task_memory + (var.log_router_enabled ? var.log_router_memory : 0) + (local.enable_amp_metrics_sidecar ? var.prometheus_agent_memory : 0)
  node_env                        = local.environment
  ecs_instance_type               = var.instance_type
  ssh_key_pair_name               = local.ecs_cluster_name
  ecs_instance_desired_capacity   = var.ecs_instance_desired_capacity
  ecs_instance_max_capacity       = var.ecs_instance_max_capacity
  ecs_instance_min_capacity       = var.ecs_instance_min_capacity
  alb_http_listener_rule_priority = var.alb_http_listener_rule_priority

  all_azs_subnets = var.all_azs_subnets

  # Generic function to get AZs that support a specific instance type offering
  get_compatible_azs = [
    for az in data.aws_availability_zones.available.names :
    az if contains(data.aws_ec2_instance_type_offerings.instance_type_offerings.locations, az)
  ]

  # Get common subnet IDs that are compatible with ec2 instance type and provided AZs
  compatible_subnet_ids = [
    for subnet in local.all_azs_subnets :
    subnet.id if contains(local.get_compatible_azs, subnet.availability_zone)
  ]

  # Check if running on Windows
  is_windows = length(regexall("^[A-Z]:", path.cwd)) > 0

  # Define OS-specific interpreters
  bash_windows = ["PowerShell", "-Command"]
  bash_unix    = ["/bin/bash", "-c"]

  # Extract TRUE apex domain (last 2 parts) from host_header or environment_domain_name
  # This ensures we get the actual zone name for Cloudflare lookups
  # e.g., dev.embeddings.api.com -> api.com
  #       platform.orgname.ai -> orgname.ai
  host_header_parts            = length(var.host_header) > 0 ? split(".", var.host_header[0]) : []
  apex_domain_from_host_header = length(local.host_header_parts) >= 2 ? join(".", slice(local.host_header_parts, length(local.host_header_parts) - 2, length(local.host_header_parts))) : null

  env_domain_parts     = split(".", var.environment_domain_name)
  apex_domain_from_env = length(local.env_domain_parts) >= 2 ? join(".", slice(local.env_domain_parts, length(local.env_domain_parts) - 2, length(local.env_domain_parts))) : var.environment_domain_name

  apex_domain = local.apex_domain_from_host_header != null ? local.apex_domain_from_host_header : local.apex_domain_from_env

  # Identify host headers explicitly passed that are NOT the environment domain
  # and end with the same apex domain (to be created in Cloudflare)
  non_env_host_headers = [
    for h in var.host_header : h
    if lower(h) != lower(var.environment_domain_name) &&
    endswith(lower(h), ".${lower(local.apex_domain)}")
  ]
}
