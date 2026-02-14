# Fetch cluster by name
data "aws_ecs_cluster" "ecs_cluster" {
  cluster_name = local.ecs_cluster_name
}

# Fetch current AWS region
data "aws_region" "current" {}

# Fetch current AWS account ID
data "aws_caller_identity" "current" {}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ec2_instance_type_offerings" "instance_type_offerings" {
  filter {
    name   = "instance-type"
    values = [var.instance_type]
  }

  filter {
    name   = "location"
    values = data.aws_availability_zones.available.names
  }

  location_type = "availability-zone"
}

data "aws_ami" "ecs_optimized_arm64" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-ecs-hvm-*-arm64-ebs"]
  }
}

