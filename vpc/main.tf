# ============================================================================
# VPC MODULE - Secure network infrastructure with public/private separation
# ============================================================================

locals {
  environment  = terraform.workspace
  service_name = "${var.service_name_prefix}-${local.environment}"

  # Select the first N available AZs based on az_count
  azs = slice(
    data.aws_availability_zones.available.names,
    0,
    min(var.az_count, length(data.aws_availability_zones.available.names))
  )

  # NAT gateway count: 1 if single_nat_gateway, otherwise one per AZ
  nat_gateway_count = var.enable_nat_gateway ? (var.single_nat_gateway ? 1 : length(local.azs)) : 0
}

# Data sources
data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_region" "current" {}

# ============================================================================
# VPC AND INTERNET GATEWAY
# ============================================================================

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_hostnames = true
  enable_dns_support   = true

  tags = {
    Name        = local.service_name
    Environment = local.environment
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id

  tags = {
    Name        = "${local.service_name}-igw"
    Environment = local.environment
  }
}

# ============================================================================
# PUBLIC SUBNETS (for ALB, NAT Gateways)
# ============================================================================

resource "aws_subnet" "public" {
  count                   = length(local.azs)
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index)
  availability_zone       = local.azs[count.index]
  map_public_ip_on_launch = true

  tags = {
    Name        = "${local.service_name}-public-${count.index + 1}"
    Environment = local.environment
    Tier        = "Public"
  }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name        = "${local.service_name}-public-rt"
    Environment = local.environment
  }
}

resource "aws_route_table_association" "public" {
  count          = length(local.azs)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

# ============================================================================
# PRIVATE SUBNETS (for ECS instances, RDS, backend services)
# ============================================================================

resource "aws_subnet" "private" {
  count                   = length(local.azs)
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, 100 + count.index)
  availability_zone       = local.azs[count.index]
  map_public_ip_on_launch = false

  tags = {
    Name        = "${local.service_name}-private-${count.index + 1}"
    Environment = local.environment
    Tier        = "Private"
  }
}

# ============================================================================
# NAT GATEWAYS (in public subnets, for private subnet internet access)
# ============================================================================

resource "aws_eip" "nat" {
  count  = local.nat_gateway_count
  domain = "vpc"

  tags = {
    Name        = var.single_nat_gateway ? "${local.service_name}-nat-eip" : "${local.service_name}-nat-eip-${count.index + 1}"
    Environment = local.environment
  }

  depends_on = [aws_internet_gateway.igw]
}

resource "aws_nat_gateway" "main" {
  count         = local.nat_gateway_count
  allocation_id = aws_eip.nat[count.index].id
  subnet_id     = aws_subnet.public[count.index].id

  tags = {
    Name        = var.single_nat_gateway ? "${local.service_name}-nat-gw" : "${local.service_name}-nat-gw-${count.index + 1}"
    Environment = local.environment
  }

  depends_on = [aws_internet_gateway.igw]
}

# ============================================================================
# PRIVATE ROUTE TABLES (one per AZ, routing to NAT gateway)
# ============================================================================

resource "aws_route_table" "private" {
  count  = var.enable_nat_gateway ? length(local.azs) : 0
  vpc_id = aws_vpc.main.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = var.single_nat_gateway ? aws_nat_gateway.main[0].id : aws_nat_gateway.main[count.index].id
  }

  tags = {
    Name        = "${local.service_name}-private-rt-${count.index + 1}"
    Environment = local.environment
  }
}

resource "aws_route_table_association" "private" {
  count          = var.enable_nat_gateway ? length(local.azs) : 0
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}
