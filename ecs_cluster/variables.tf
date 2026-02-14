variable "service_name_prefix" {
  description = "Prefix of the service name"
  type        = string
}

variable "chat_service_name_prefix" {
  description = "Prefix of the chat service name"
  type        = string
}

variable "websocket_service_name_prefix" {
  description = "Prefix of the websocket service name"
  type        = string
}

variable "vpc_id" {
  description = "ID of the VPC (from vpc module)"
  type        = string
}

variable "public_subnet_ids" {
  description = "List of public subnet IDs for ALB (from vpc module)"
  type        = list(string)
}

variable "private_subnet_ids" {
  description = "List of private subnet IDs for ECS instances (from vpc module)"
  type        = list(string)
}


variable "allowed_ingress_cidr_alb" {
  description = "Allowed ingress CIDR blocks for ALB"
  type        = list(string)
}

variable "aws_account_id" {
  description = "Map of AWS account IDs for each environment"
  type        = string
}

variable "ecs_image_tag" {
  description = "AWS region"
  type        = string
  default     = ""
}

variable "allowed_ingress_cidr_ssh" {
  description = "Allowed ingress CIDR blocks for SSH"
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}


variable "node_env" {
  description = "Node environment"
  type        = map(string)
}

variable "axiom_token" {
  description = "Axiom token that will be passed to ECS Task Definition as an environment variable"
  type        = string
  sensitive   = true
}

variable "image_repository_url" {
  description = "The URL of the ECR repository where container images are stored"
  type        = string
}

variable "chat_image_tag" {
  description = "Tag for the Docker image to be used for the chat service"
  type        = string
  default     = ""
}

variable "websocket_image_tag" {
  description = "Tag for the Docker image to be used for the websocket service"
  type        = string
  default     = ""
}

variable "external_capacity_providers" {
  description = "List of external capacity provider names to be associated with the ECS cluster"
  type        = list(string)
  default     = []
}

variable "high_elb_5xx_error_count_threshold" {
  description = "Threshold for the high ALB 5xx error count alarm (absolute count in 5-minute period)"
  type        = number
  default     = 15000
}
