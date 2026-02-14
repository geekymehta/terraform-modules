resource "aws_lb" "ecs_alb" {
  name               = local.service_name
  internal           = false
  load_balancer_type = "application"
  security_groups    = [aws_security_group.alb_sg.id]
  subnets            = local.alb_subnet_ids

  idle_timeout                     = 300
  enable_cross_zone_load_balancing = true
  enable_deletion_protection       = true
  enable_http2                     = true

  tags = {
    Name = local.service_name
  }

  lifecycle {
    create_before_destroy = true
  }
}

