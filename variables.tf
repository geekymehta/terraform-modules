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

variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "az_count" {
  description = "Number of Availability Zones to use"
  type        = number
}


variable "allowed_ingress_cidr_alb" {
  description = "Allowed ingress CIDR blocks for ALB"
  type        = list(string)
}

variable "aws_region" {
  description = "AWS region"
  type        = string
}

variable "allowed_ingress_cidr_ssh" {
  description = "Allowed ingress CIDR blocks for SSH"
  type        = list(string)
  default     = ["0.0.0.0/0"] # Replace with a more restrictive CIDR block if needed
}


variable "node_env" {
  description = "Node environment"
  type        = map(string)
  default = {
    dev  = "dev"
    uat  = "uat"
    prod = "prod"
  }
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

variable "orgname_platform_image_tag" {
  description = "Tag for the Docker image to be used for the orgname platform service"
  type        = string
  default     = ""
}

variable "embedding_image_repository_url" {
  description = "URL of the Docker image repository for the embedding service"
  type        = string
  default     = "semitechnologies/transformers-inference"
}

variable "embedding_image_tag" {
  description = "Tag for the Docker image to be used for the embedding service"
  type        = string
  default     = "sentence-transformers-all-mpnet-base-v2"
}

variable "github_repo" {
  description = "GitHub repository in format 'owner/repo' "
  type        = string
  default     = "orgname-AI/orgname-backend-infrastructure"
}

variable "axiom_domain" {
  description = "Axiom API domain (api.axiom.co for US, api.eu.axiom.co for EU)"
  type        = string
  default     = "api.axiom.co"
}

variable "typesense_exporter_image" {
  description = "Docker image URL for the Typesense Prometheus exporter"
  type        = string
  default     = "149254576870.dkr.ecr.us-east-1.amazonaws.com/typesense-prometheus-exporter:5cf76d9a"
}

variable "kinesis_consumer_image_tag" {
  description = "Tag for the Docker image to be used for the kinesis consumer service"
  type        = string
  default     = ""
}

variable "amp_workspace_id_override" {
  description = "Optional AMP workspace id to use outside prod (or to override the prod-created workspace). If empty, non-prod AMP sidecars are disabled."
  type        = string
  default     = ""
}

variable "enable_nat_gateway" {
  description = "Enable NAT gateways for private subnets"
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "Use a single NAT gateway for all AZs (cost optimization for non-prod). Set to true for dev/uat."
  type        = bool
  default     = false
}

variable "enable_vpc_flow_logs" {
  description = "Enable VPC Flow Logs for network traffic monitoring"
  type        = bool
  default     = false
}

variable "enable_vpc_endpoints" {
  description = "Enable VPC endpoints for ECR, S3, and CloudWatch Logs to reduce NAT gateway costs"
  type        = bool
  default     = true
}
