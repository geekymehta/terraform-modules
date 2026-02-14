resource "aws_ecs_capacity_provider" "ecs_capacity_provider" {
  name = local.service_name

  auto_scaling_group_provider {
    auto_scaling_group_arn = aws_autoscaling_group.ecs_asg.arn
    managed_scaling {
      status                 = "ENABLED"
      target_capacity        = 90 # 10% buffer for the autoscaling group
      instance_warmup_period = 60
    }
    managed_draining = "DISABLED"
  }
}

# Launch Template and Autoscaling Group for Chat Service
resource "aws_launch_template" "ecs_launch_template" {
  name_prefix   = local.service_name
  image_id      = data.aws_ami.ecs_optimized_arm64.id # ECS optimized Amazon Linux 2 AMI for ARM64
  instance_type = local.ecs_instance_type

  iam_instance_profile {
    name = var.iam_instance_profile_name
  }

  key_name = local.ssh_key_pair_name

  network_interfaces {
    associate_public_ip_address = true
    security_groups             = [var.ecs_sg_id]
  }

  user_data = base64encode(templatefile("${path.module}/ecs_user_data.sh", {
    aws_ecs_cluster_name = local.ecs_cluster_name
  }))

  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = local.service_name
    }
  }
}

resource "aws_autoscaling_group" "ecs_asg" {
  name                = local.service_name
  desired_capacity    = local.ecs_instance_desired_capacity
  max_size            = local.ecs_instance_max_capacity
  min_size            = local.ecs_instance_min_capacity
  vpc_zone_identifier = local.compatible_subnet_ids

  launch_template {
    id      = aws_launch_template.ecs_launch_template.id
    version = "$Latest"
  }

  timeouts {
    delete = "1h"
  }

  tag {
    key                 = "Name"
    value               = local.service_name
    propagate_at_launch = true
  }

  lifecycle {
    ignore_changes = [
      desired_capacity,
      tag,
    ]
  }
}

# lifecycle hook to waiting for ec2 instances to drain connections before termination
resource "aws_autoscaling_lifecycle_hook" "ecs_instance_termination_hook" {
  name                   = "managed-instance-draining-termination-hook"
  autoscaling_group_name = aws_autoscaling_group.ecs_asg.name
  lifecycle_transition   = "autoscaling:EC2_INSTANCE_TERMINATING"
  default_result         = "CONTINUE"

  # the instance has 6 minutes to shut down gracefully
  # this give load balancer enough time to drain connections which is set to 5 minutes
  heartbeat_timeout = 360 # in seconds
}

resource "null_resource" "add_capacity_provider" {
  triggers = {
    # always_run           = timestamp()
    capacity_provider_id = aws_ecs_capacity_provider.ecs_capacity_provider.id
    cluster_name         = local.ecs_cluster_name
  }

  provisioner "local-exec" {
    interpreter = local.bash_unix
    command     = "${path.module}/add_capacity_provider.sh ${local.ecs_cluster_name} ${aws_ecs_capacity_provider.ecs_capacity_provider.name}"
  }

  depends_on = [aws_ecs_capacity_provider.ecs_capacity_provider]
}
