variable "vpc_cidr" {
  description = "CIDR block for the VPC"
  type        = string
}

variable "service_name_prefix" {
  description = "Prefix for naming resources"
  type        = string
}

variable "az_count" {
  description = "Number of availability zones to use for subnets"
  type        = number
  default     = 3
}

variable "enable_nat_gateway" {
  description = "Enable NAT gateways for private subnets"
  type        = bool
  default     = true
}

variable "single_nat_gateway" {
  description = "Use a single NAT gateway for all AZs (cost optimization for non-prod)"
  type        = bool
  default     = false
}

variable "enable_vpc_flow_logs" {
  description = "Enable VPC Flow Logs for network traffic monitoring"
  type        = bool
  default     = false
}

variable "enable_vpc_endpoints" {
  description = "Enable VPC endpoints for ECR, S3, and CloudWatch Logs"
  type        = bool
  default     = true
}
