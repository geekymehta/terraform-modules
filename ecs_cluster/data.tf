data "aws_ami" "ecs_optimized_arm64" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["amzn2-ami-ecs-hvm-*-arm64-ebs"]
  }
}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ec2_instance_type_offerings" "chat_instance_type_offerings" {
  filter {
    name   = "instance-type"
    values = [local.chat_ecs_instance_type]
  }

  filter {
    name   = "location"
    values = data.aws_availability_zones.available.names
  }

  location_type = "availability-zone"
}

# to fetch the image that is currently running in the ECS chat service
data "aws_ecs_service" "current_chat_service" {
  count        = local.use_current_image ? 1 : 0
  service_name = local.chat_service_name
  cluster_arn  = aws_ecs_cluster.ecs_cluster.arn

  depends_on = [aws_ecs_cluster.ecs_cluster]
}

data "aws_ecs_container_definition" "chat_container" {
  count           = local.use_current_image ? 1 : 0
  task_definition = data.aws_ecs_service.current_chat_service[0].task_definition
  container_name  = local.chat_service_name
}

data "cloudflare_zones" "zone_id" {
  filter {
    name = local.base_domain_name
  }
}
