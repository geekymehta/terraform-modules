variable "ecs_cluster_name_prefix" {
  description = "The name of the ECS cluster"
  type        = string
}

variable "service_name_prefix" {
  description = "The name of the ECS service"
  type        = string
}

variable "vpc_id" {
  description = "The ID of the VPC where the ECS Cluster and ALB is deployed"
  type        = string
}

variable "alb_http_listener_rule_priority" {
  description = "Priority for the ALB HTTP listener rule"
  type        = number
}

variable "max_service_capacity" {
  description = "The maximum number of tasks for the ECS service"
  type        = number
}

variable "min_service_capacity" {
  description = "The minimum number of tasks for the ECS service"
  type        = number
}

variable "image_tag" {
  description = "The tag of the Docker image to use for the ECS service"
  type        = string
}

variable "task_cpu" {
  description = "The CPU units for the ECS task"
  type        = number
}

variable "task_memory" {
  description = "The memory (in MiB) for the ECS task"
  type        = number
}

variable "axiom_token" {
  description = "The Axiom token for the ECS service"
  type        = string
  default     = ""
}

variable "axiom_domain" {
  description = "Axiom API domain (api.axiom.co for US, api.eu.axiom.co for EU)"
  type        = string
  default     = "api.axiom.co"
}

variable "log_router_enabled" {
  description = "Whether to include the FireLens log router sidecar and route app logs via FireLens"
  type        = bool
  default     = false
}

variable "secrets_manager_arn" {
  description = "ARN of the Secrets Manager secret containing sensitive values"
  type        = string
}

variable "image_repository_url" {
  description = "The URL of the Docker image repository"
  type        = string
}

variable "instance_type" {
  description = "The instance type for ECS tasks"
  type        = string
  default     = "t4g.small" # Example default value, can be overridden
}

variable "ecs_instance_desired_capacity" {
  description = "The desired capacity of the ECS instances"
  type        = number
  default     = 1
}

variable "ecs_instance_max_capacity" {
  description = "The maximum capacity of the ECS instances"
  type        = number
}

variable "ecs_instance_min_capacity" {
  description = "The minimum capacity of the ECS instances"
  type        = number
}

variable "all_azs_subnets" {
  description = "List of all subnets across availability zones"
  type = list(object({
    id                = string
    availability_zone = string
  }))
}

variable "ecs_task_execution_role_arn" {
  description = "The ARN of the ECS task execution role"
  type        = string
}

variable "health_check_path" {
  description = "The health check path for the ECS service"
  type        = string
}

variable "health_check_timeout" {
  description = "The timeout for the health check"
  type        = number
  default     = 2
}

variable "ecs_alb_arn" {
  description = "The ARN of the ECS Application Load Balancer"
  type        = string
}

variable "path_pattern" {
  description = "The path pattern for the ALB listener rule"
  type        = list(string)
  default     = []
}

variable "host_header" {
  description = "The host header values for the ALB listener rule"
  type        = list(string)
  default     = []
}

variable "alb_hostname" {
  description = "The DNS name of the ECS Application Load Balancer"
  type        = string
}

variable "environment_domain_name" {
  description = "Environment domain name (e.g., dev.api.com) used to detect non-env host headers"
  type        = string
}

variable "iam_instance_profile_name" {
  description = "The name of the IAM instance profile for ECS instances"
  type        = string
}

variable "ecs_sg_id" {
  description = "The security group ID for the ECS instances"
  type        = string
}

variable "ecs_alarms_sns_topic_arn" {
  description = "The ARN of the SNS topic for ECS alarms"
  type        = string
}

variable "enable_task_count_alarm" {
  description = "Whether to enable the task count low alarm"
  type        = bool
  default     = false
}

variable "task_count_alarm_threshold" {
  description = "Threshold for the task count low alarm"
  type        = number
  default     = 1
}


variable "container_port" {
  description = "The port that the container exposes"
  type        = number
  default     = 3080
}

variable "environment_variables" {
  description = "Map of custom environment variables to set in the container"
  type        = map(string)
  default     = {}
}

variable "secret_environment_variables" {
  description = "Map of env var name -> JSON key in the Secrets Manager secret"
  type        = map(string)
  default     = {}
}

variable "secrets_manager_secret_arn" {
  description = "ARN of the per-environment Secrets Manager secret containing JSON"
  type        = string
}

variable "log_router_cpu" {
  description = "CPU units allocated for the log router container (Fluent Bit)"
  type        = number
  default     = 128
}

variable "log_router_memory" {
  description = "Memory (in MiB) allocated for the log router container (Fluent Bit)"
  type        = number
  default     = 256
}

variable "enable_max_task_count_alarm" {
  description = "Whether to enable the task count high alarm"
  type        = bool
  default     = false
}

variable "max_running_tasks_threshold" {
  description = "Threshold for the task count high alarm"
  type        = number
  default     = 50
}

variable "deployment_minimum_healthy_percent" {
  description = "ECS deployment minimum healthy percent"
  type        = number
  default     = 100
}

variable "deployment_maximum_percent" {
  description = "ECS deployment maximum percent"
  type        = number
  default     = 200
}

variable "create_cloudflare_dns_records" {
  description = "Whether to create Cloudflare DNS records for this service"
  type        = bool
  default     = false
}

variable "create_acm_certificates" {
  description = "Whether to create ACM certificates for domains specified in host_header"
  type        = bool
  default     = false
}

variable "enable_container_healthcheck" {
  description = "Whether to enable container health checks for the ECS task"
  type        = bool
  default     = false
}

variable "container_healthcheck_command" {
  description = "The command to run for the container health check"
  type        = list(string)
  default     = []
}

variable "container_healthcheck_interval" {
  description = "Time period in seconds between health checks"
  type        = number
  default     = 30
}

variable "container_healthcheck_timeout" {
  description = "Time period in seconds to wait for a health check to succeed"
  type        = number
  default     = 5
}

variable "container_healthcheck_retries" {
  description = "Number of consecutive failures required before marking container unhealthy"
  type        = number
  default     = 3
}

variable "container_healthcheck_start_period" {
  description = "Grace period in seconds during which failed health checks don't count toward unhealthy retries"
  type        = number
  default     = 60
}

variable "enable_asg_capacity_alarm" {
  description = "Whether to enable the autoscaling group capacity usage alarm"
  type        = bool
  default     = false
}

variable "asg_capacity_alarm_threshold" {
  description = "Threshold percentage (0-100) for the ASG capacity alarm"
  type        = number
  default     = 90
}

variable "cpu_target_value" {
  description = "Target CPU utilization percentage for autoscaling (0-100)"
  type        = number
  default     = 70
}

variable "scale_in_cooldown" {
  description = "Cooldown period in seconds after a scale-in activity"
  type        = number
  default     = 60
}

variable "severe_traffic_drop_threshold" {
  description = "Threshold for the severe traffic drop alarm"
  type        = number
  default     = 100
}

variable "severe_traffic_drop_anomaly_band" {
  description = "Band for the severe traffic drop anomaly detection"
  type        = number
  default     = 4
}

variable "disable_load_balancer" {
  description = "Whether to disable ALB target group and listener rule creation for this service"
  type        = bool
  default     = false
}

variable "enable_amp_metrics_sidecar" {
  description = "If true, add a Prometheus agent sidecar that scrapes the app /metrics endpoint and remote_writes to AMP (SigV4). Intended to be enabled only for chat."
  type        = bool
  default     = false
}

variable "custom_iam_policy_file_name" {
  description = "Optional: Filename of a custom IAM policy JSON in microservice_configs/custom_iam_policies/. Leave empty for no custom policy."
  type        = string
  default     = ""
}


variable "amp_workspace_id" {
  description = "Amazon Managed Prometheus (AMP) workspace id. If empty, AMP remote_write is disabled even if the sidecar flag is true."
  type        = string
  default     = ""
}

variable "managed_policy_arns" {
  description = "Optional: List of AWS managed policy ARNs to attach to the task role (e.g., arn:aws:iam::aws:policy/CloudWatchFullAccessV2)"
  type        = list(string)
  default     = []
}

variable "high_5xx_error_count_threshold" {
  description = "Threshold for the high 5xx error count alarm"
  type        = number
  default     = 20
}

variable "prometheus_agent_image" {
  description = "Prometheus image to run as an ECS sidecar in agent mode."
  type        = string
  default     = "prom/prometheus:latest"
}

variable "prometheus_agent_cpu" {
  description = "CPU units allocated for the Prometheus agent sidecar."
  type        = number
  default     = 128
}

variable "prometheus_agent_memory" {
  description = "Memory (in MiB) allocated for the Prometheus agent sidecar."
  type        = number
  default     = 256
}
