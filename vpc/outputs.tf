# ============================================================================
# VPC OUTPUTS
# ============================================================================

output "vpc_id" {
  description = "The ID of the VPC"
  value       = aws_vpc.main.id
}

output "vpc_cidr_block" {
  description = "The CIDR block of the VPC"
  value       = aws_vpc.main.cidr_block
}

output "internet_gateway_id" {
  description = "The ID of the Internet Gateway"
  value       = aws_internet_gateway.igw.id
}

# --- Public Subnets ---

output "public_subnet_ids" {
  description = "List of public subnet IDs (for ALB, NAT gateways)"
  value       = aws_subnet.public[*].id
}

output "public_subnets" {
  description = "List of public subnet details"
  value = [
    for i, subnet in aws_subnet.public : {
      id                = subnet.id
      availability_zone = subnet.availability_zone
      cidr_block        = subnet.cidr_block
    }
  ]
}

output "public_route_table_id" {
  description = "The ID of the public route table"
  value       = aws_route_table.public.id
}

# --- Private Subnets ---

output "private_subnet_ids" {
  description = "List of private subnet IDs (for ECS, RDS, backend services)"
  value       = aws_subnet.private[*].id
}

output "private_subnets" {
  description = "List of private subnet details"
  value = [
    for i, subnet in aws_subnet.private : {
      id                = subnet.id
      availability_zone = subnet.availability_zone
      cidr_block        = subnet.cidr_block
    }
  ]
}

output "private_route_table_ids" {
  description = "List of private route table IDs"
  value       = aws_route_table.private[*].id
}

# --- NAT Gateways ---

output "nat_gateway_ids" {
  description = "List of NAT Gateway IDs"
  value       = aws_nat_gateway.main[*].id
}

output "nat_eip_public_ips" {
  description = "List of Elastic IP addresses allocated to NAT Gateways"
  value       = aws_eip.nat[*].public_ip
}

# --- Availability Zones ---

output "available_azs" {
  description = "List of availability zones in use"
  value       = local.azs
}

# --- Backward Compatibility ---
# The following outputs maintain compatibility with modules that
# reference the old output names (e.g., microservices, monitoring modules)

output "all_azs_subnets" {
  description = "All subnets with details (backward compatible format using private subnets)"
  value = [
    for i, subnet in aws_subnet.private : {
      id                = subnet.id
      availability_zone = subnet.availability_zone
      cidr_block        = subnet.cidr_block
    }
  ]
}

output "all_azs_subnet_ids" {
  description = "List of all subnet IDs (backward compatible, returns private subnet IDs)"
  value       = aws_subnet.private[*].id
}
