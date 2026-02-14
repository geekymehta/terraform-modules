# fetch cluster by name
data "aws_ecs_cluster" "ecs_cluster" {
  cluster_name = local.ecs_cluster_name
}

# fetch current AWS region
data "aws_region" "current" {}

data "aws_caller_identity" "current" {}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ec2_instance_type_offerings" "instance_type_offerings" {
  filter {
    name   = "instance-type"
    values = [local.ecs_instance_type]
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

// arn of https listener
data "aws_lb_listener" "https_listener" {
  load_balancer_arn = var.ecs_alb_arn
  port              = 443
}

// ALB data source for monitoring
data "aws_lb" "alb" {
  arn = var.ecs_alb_arn
}

# to fetch the image that is currently running in the ECS service
data "aws_ecs_service" "current_service" {
  count        = local.use_current_image ? 1 : 0
  service_name = local.service_name
  cluster_arn  = data.aws_ecs_cluster.ecs_cluster.arn
}

data "aws_ecs_container_definition" "container" {
  count           = local.use_current_image ? 1 : 0
  task_definition = data.aws_ecs_service.current_service[0].task_definition
  container_name  = local.service_name
}
