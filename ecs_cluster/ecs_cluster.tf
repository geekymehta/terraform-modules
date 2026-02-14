resource "aws_ecs_cluster" "ecs_cluster" {
  name = local.service_name

  setting {
    name  = "containerInsights"
    value = "enabled"
  }
}


# Associate capacity providers with the ECS cluster
# All capacity providers come from the microservices modules
resource "aws_ecs_cluster_capacity_providers" "ecs_cluster" {
  cluster_name = aws_ecs_cluster.ecs_cluster.name

  capacity_providers = var.external_capacity_providers

  lifecycle {
    create_before_destroy = true
  }
}
