# Local values to handle environment-specific configurations
locals {
  # Append environment to resource names
  environment = terraform.workspace

  # Get the account ID for the current environment
  aws_account_id = var.aws_account_id

  # service name with environment
  service_name      = "${var.service_name_prefix}-${local.environment}"
  chat_service_name = "${var.chat_service_name_prefix}-${local.environment}"

  ssh_key_pair_name = "${var.service_name_prefix}-${local.environment}"

  # Use the current image if no image tag is provided 
  use_current_image = var.chat_image_tag == ""


  # Generic function to get AZs that support a specific instance type offering
  get_compatible_azs = {
    "${var.chat_service_name_prefix}" = [
      for az in data.aws_availability_zones.available.names :
      az if contains(data.aws_ec2_instance_type_offerings.chat_instance_type_offerings.locations, az)
    ]
  }

  # Get subnet IDs that are compatible with each service type
  compatible_subnet_ids = {
    "${var.chat_service_name_prefix}" = [
      for subnet in aws_subnet.all_azs_subnets :
      subnet.id if contains(local.get_compatible_azs[var.chat_service_name_prefix], subnet.availability_zone)
    ]
  }

  # Use chat service compatible subnets for ALB
  # Ensure we have at least 2 subnets for ALB HA requirements
  alb_subnet_ids = length(local.compatible_subnet_ids[var.chat_service_name_prefix]) >= 2 ? local.compatible_subnet_ids[var.chat_service_name_prefix] : [for subnet in aws_subnet.all_azs_subnets : subnet.id]

  # Instance and scaling configurations for different environments
  environment_settings = {
    dev = {
      "${var.chat_service_name_prefix}" = {
        instance_type        = "t4g.small" # has 2 vCPU and 2GB memory
        desired_capacity     = 1           # desired instances count
        max_capacity         = 5           # max instances count
        min_capacity         = 1           # min instances count
        task_cpu             = 1024        # 1 vCPU units for the task
        task_memory          = 1800        # 1.8 GiB memory for the task
        min_service_capacity = 1           # min task count
        max_service_capacity = 5           # max task count
        default_app_count    = 1           # desired task count
      }
      domain_name         = "dev.api.com"
      legacy_chat_domain  = "dev.chat.api.com"
      cloudflare_cert_arn = "arn:aws:acm:us-east-1:665773271055:certificate/e9b594ca-65f1-4d81-b196-a2bf080222ee"
      orgname_ai_cert_arn = "arn:aws:acm:us-east-1:665773271055:certificate/b2b9d7ef-9325-41b2-9b23-4e9688d87d21"

      # TODO: Delete this block after the migration to the new ECS services is completed
      instance_type        = "a1.medium"
      desired_capacity     = 1
      max_capacity         = 5
      min_capacity         = 1
      task_cpu             = 1024 # 1 vCPUs
      task_memory          = 1800
      old_domain_name      = "dev.ws.api.com"
      min_service_capacity = 1
      max_service_capacity = 5
      app_count            = 1
      node_env             = "dev"
    }

    uat = {
      "${var.chat_service_name_prefix}" = {
        instance_type        = "t4g.small" # has 2 vCPU and 2GB memory
        desired_capacity     = 1           # desired instances count
        max_capacity         = 5           # max instances count
        min_capacity         = 1           # min instances count
        task_cpu             = 1024        # 1 vCPU units for the task
        task_memory          = 1800        # 1.8 GiB memory for the task
        min_service_capacity = 1           # min task count
        max_service_capacity = 5           # max task count
        default_app_count    = 1           # desired task count
      }

      domain_name         = "uat.api.com"
      legacy_chat_domain  = "uat.chat.api.com"
      cloudflare_cert_arn = "arn:aws:acm:us-east-1:665773271055:certificate/e9b594ca-65f1-4d81-b196-a2bf080222ee"
      orgname_ai_cert_arn = "arn:aws:acm:us-east-1:665773271055:certificate/b2b9d7ef-9325-41b2-9b23-4e9688d87d21"

      # TODO: Delete this block after the migration to the new ECS services is completed
      instance_type        = "a1.medium"
      desired_capacity     = 1    // desired instances count
      max_capacity         = 5    // max allowed instances count    
      min_capacity         = 1    // min instances count
      task_cpu             = 1024 # 1 vCPUs
      task_memory          = 1800 # ~1.8 GiB memory
      old_domain_name      = "uat.ws.api.com"
      min_service_capacity = 1  // min task capacity
      max_service_capacity = 10 // max task capacity
      app_count            = 1  //desired task count
      node_env             = "uat"
    }
    prod = {
      "${var.chat_service_name_prefix}" = {
        instance_type        = "c8g.xlarge" # has 4 vCPU and 8GB memory
        desired_capacity     = 1            # desired instances count
        max_capacity         = 500          # max instances count
        min_capacity         = 1            # min instances count
        task_cpu             = 1024         # 1 vCPU units for the task
        task_memory          = 3600         # 3.6 GiB memory for the task
        min_service_capacity = 2            # min task count
        max_service_capacity = 1000         # max task count
        default_app_count    = 2            # desired task count
      }

      domain_name         = "prod.api.com"
      legacy_chat_domain  = "chat.api.com"
      cloudflare_cert_arn = "arn:aws:acm:us-east-1:149254576870:certificate/97f9ef05-c172-4a6a-b436-5416a94d16e7"
      orgname_ai_cert_arn = "arn:aws:acm:us-east-1:149254576870:certificate/199756c2-d860-4021-bcbd-46d7748b416f"

      # TODO: Delete this block after the migration to the new ECS services is completed
      instance_type        = "a1.medium"
      desired_capacity     = 1    // desired instances count
      max_capacity         = 25   // max allowed instances count
      min_capacity         = 1    // min instances count
      task_cpu             = 1024 # 1 vCPUs
      task_memory          = 1800 # ~1.8 GiB memory
      old_domain_name      = "ws.api.com"
      min_service_capacity = 1  // min task capacity 
      max_service_capacity = 25 // max task capacity
      app_count            = 1  //desired task count
      node_env             = "prod"
    }
  }
  base_domain_name = "api.com"
  domain_name      = lookup(local.environment_settings[local.environment], "domain_name", "${local.environment}.api.com")

  # Get instance type and scaling config for chat service based on environment
  chat_health_check_path    = "/chat/health"
  chat_ecs_instance_type    = lookup(local.environment_settings[local.environment][var.chat_service_name_prefix], "instance_type", "t4g.medium")
  chat_ecs_desired_capacity = lookup(local.environment_settings[local.environment][var.chat_service_name_prefix], "desired_capacity", 1)
  chat_ecs_max_capacity     = lookup(local.environment_settings[local.environment][var.chat_service_name_prefix], "max_capacity", 5)
  chat_ecs_min_capacity     = lookup(local.environment_settings[local.environment][var.chat_service_name_prefix], "min_capacity", 1)
  chat_task_cpu             = lookup(local.environment_settings[local.environment][var.chat_service_name_prefix], "task_cpu", 1024)
  chat_task_memory          = lookup(local.environment_settings[local.environment][var.chat_service_name_prefix], "task_memory", 1800)
  chat_max_service_capacity = lookup(local.environment_settings[local.environment][var.chat_service_name_prefix], "max_service_capacity", 5)
  chat_min_service_capacity = lookup(local.environment_settings[local.environment][var.chat_service_name_prefix], "min_service_capacity", 1)
  chat_app_count            = lookup(local.environment_settings[local.environment][var.chat_service_name_prefix], "default_app_count", 1)
  chat_image_tag = local.use_current_image ? try(
    split(":",
    data.aws_ecs_container_definition.chat_container[0].image)[1],
    null
  ) : var.chat_image_tag
  current_chat_app_count = try(
    length(data.aws_ecs_service.current_chat_service) > 0 ?
    data.aws_ecs_service.current_chat_service[0].desired_count : lookup(local.environment_settings[local.environment][var.chat_service_name_prefix], "default_app_count", local.chat_app_count),
  )
  chat_server_routes = [
    "/chat*",
    "/conversation-image*"
  ]
  legacy_chat_domain  = lookup(local.environment_settings[local.environment], "legacy_chat_domain", "${local.environment}.chat.api.com")
  cloudflare_cert_arn = lookup(local.environment_settings[local.environment], "cloudflare_cert_arn", "")
  orgname_ai_cert_arn = lookup(local.environment_settings[local.environment], "orgname_ai_cert_arn", "")


  # orgname_api_apex_domain = "api.com"

  node_env = lookup(local.environment_settings[local.environment], "node_env", var.node_env[local.environment])

  # Environment-specific autoscaling configurations
  autoscaling_config = {
    dev = {
      scale_in_cooldown  = 60
      scale_out_cooldown = 60
      step_cooldown      = 60
      cpu_step_scale_2   = 2
    }
    uat = {
      scale_in_cooldown  = 60
      scale_out_cooldown = 60
      step_cooldown      = 60
      cpu_step_scale_2   = 2
    }
    prod = {
      scale_in_cooldown  = 30 # Keep existing prod values
      scale_out_cooldown = 30 # Keep existing prod values
      step_cooldown      = 30 # Keep existing prod values
      cpu_step_scale_2   = 3  # Keep existing prod values
    }
  }

  # Get current environment autoscaling config
  current_autoscaling_config = local.autoscaling_config[local.environment]
}
