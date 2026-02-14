variable "service_name_prefix" {
  description = "Prefix for the service name"
  type        = string
}

variable "ecs_cluster_name_prefix" {
  description = "The name of the ECS cluster"
  type        = string
}

variable "vpc_id" {
  description = "The ID of the VPC where the ECS Cluster is deployed"
  type        = string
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

# Monitoring-specific configuration
variable "desired_task_count" {
  description = "The desired number of tasks for the monitoring service"
  type        = number
  default     = 1
}

variable "task_cpu" {
  description = "Total CPU units for the task (includes both containers)"
  type        = number
  default     = 512
}

variable "task_memory" {
  description = "Total memory (in MiB) for the task (includes both containers)"
  type        = number
  default     = 1024
}

variable "instance_type" {
  description = "The instance type for ECS tasks"
  type        = string
  default     = "t4g.micro"
}

variable "ecs_instance_desired_capacity" {
  description = "The desired capacity of the ECS instances"
  type        = number
  default     = 1
}

variable "ecs_instance_max_capacity" {
  description = "The maximum capacity of the ECS instances"
  type        = number
  default     = 5
}

variable "ecs_instance_min_capacity" {
  description = "The minimum capacity of the ECS instances"
  type        = number
  default     = 1
}

# Typesense configuration
variable "typesense_hosts" {
  description = "List of Typesense Cloud hosts (e.g., ['node1.a1.typesense.net', 'node2.a1.typesense.net'])"
  type        = list(string)
  default     = []
}

variable "typesense_host" {
  description = "Single Typesense Cloud host (legacy, use typesense_hosts for multi-node clusters)"
  type        = string
  default     = ""
}

variable "typesense_port" {
  description = "Typesense Cloud port"
  type        = string
  default     = "443"
}

variable "typesense_protocol" {
  description = "Typesense Cloud protocol (http or https)"
  type        = string
  default     = "https"
}

variable "typesense_api_key_secret_name" {
  description = "Name of the secret key in Secrets Manager containing Typesense API key"
  type        = string
}

variable "secrets_manager_secret_arn" {
  description = "ARN of the Secrets Manager secret containing sensitive values"
  type        = string
}

# Exporter configuration
variable "exporter_image" {
  description = "Docker image for the exporter (e.g., your custom typesense-exporter image)"
  type        = string
  default     = ""
}

variable "exporter_cpu" {
  description = "CPU units for the exporter container"
  type        = number
  default     = 256
}

variable "exporter_memory" {
  description = "Memory (MiB) for the exporter container"
  type        = number
  default     = 512
}

variable "exporter_port" {
  description = "Port on which the exporter listens"
  type        = number
  default     = 8888
}

# Prometheus Agent configuration
variable "prometheus_agent_cpu" {
  description = "CPU units for the Prometheus agent container"
  type        = number
  default     = 256
}

variable "prometheus_agent_memory" {
  description = "Memory (MiB) for the Prometheus agent container"
  type        = number
  default     = 512
}

variable "scrape_interval" {
  description = "Prometheus scrape interval"
  type        = string
  default     = "30s"
}

variable "remote_write_interval" {
  description = "Prometheus remote write interval"
  type        = string
  default     = "30s"
}

# Amazon Managed Prometheus configuration
variable "amp_workspace_id" {
  description = "Amazon Managed Prometheus workspace ID for remote write"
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

