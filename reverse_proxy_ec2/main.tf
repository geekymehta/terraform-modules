resource "aws_security_group" "reverse_proxy_sg" {
  name        = "${local.service_name}-reverse-proxy-sg"
  description = "Security group for reverse proxy"
  vpc_id      = local.vpc_id

  # Allow SSH from anywhere
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "SSH access"
  }

  # Allow HTTP and HTTPS from anywhere
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP access"
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS access"
  }

  ingress {
    from_port   = local.haproxy_stats_port
    to_port     = local.haproxy_stats_port
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HAProxy stats port access"
  }

  # Allow all outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.service_name}-reverse-proxy"
  }
}

resource "aws_eip" "reverse_proxy_eip" {
  instance = aws_instance.reverse_proxy.id

  tags = {
    Name = "${local.service_name}-reverse-proxy-eip"
  }
}

resource "aws_instance" "reverse_proxy" {
  ami                         = data.aws_ami.amazon_linux_arm64.id
  instance_type               = local.instance_type
  key_name                    = local.service_name
  subnet_id                   = tolist(data.aws_subnets.public.ids)[0]
  vpc_security_group_ids      = [aws_security_group.reverse_proxy_sg.id]
  user_data_replace_on_change = true

  user_data = templatefile("${path.module}/user_data.sh", {
    haproxy_config_content = templatefile("${path.module}/template/haproxy.cfg.tpl", {
      domain_name        = local.domain_name
      haproxy_stats_port = local.haproxy_stats_port
    })
    rsyslog_config_content   = templatefile("${path.module}/template/rsyslog_haproxy.conf.tpl", {})
    logrotate_config_content = templatefile("${path.module}/template/logrotate_haproxy.conf.tpl", {})
    sysctl_config_content    = templatefile("${path.module}/template/sysctl.conf.tpl", {})
  })

  tags = {
    Name = "${local.service_name}-reverse-proxy"
  }
}

# Create a target group for the reverse proxy 
resource "aws_lb_target_group" "reverse_proxy_tg" {
  name                 = "${local.service_name}-r-proxy-tg"
  port                 = 80
  protocol             = "HTTP"
  vpc_id               = local.vpc_id
  target_type          = "instance"
  deregistration_delay = 120

  health_check {
    path                = "/chat/health"
    interval            = 31
    timeout             = 30
    healthy_threshold   = 2
    unhealthy_threshold = 10
    matcher             = "200-499"
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_lb_target_group_attachment" "reverse_proxy_instance_attach_https" {
  target_group_arn = aws_lb_target_group.reverse_proxy_tg.arn
  target_id        = aws_instance.reverse_proxy.id
  port             = 443
}


# --- Fallback Reverse Proxy Setup ---
resource "aws_security_group" "fallback_proxy_sg" {
  name        = "${local.service_name}-fallback-proxy-sg"
  description = "Security group for fallback reverse proxy"
  vpc_id      = local.vpc_id

  # Allow SSH from anywhere
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "SSH access"
  }

  # Allow HTTP and HTTPS from anywhere
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP access"
  }

  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTPS access"
  }

  # Allow all outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.service_name}-fallback-proxy"
  }
}

resource "aws_eip" "fallback_proxy_eip" {
  instance = aws_instance.fallback_proxy.id

  tags = {
    Name = "${local.service_name}-fallback-proxy-eip"
  }
}

resource "aws_instance" "fallback_proxy" {
  ami                         = data.aws_ami.amazon_linux_arm64.id
  instance_type               = local.instance_type
  key_name                    = local.service_name
  subnet_id                   = tolist(data.aws_subnets.public.ids)[0]
  vpc_security_group_ids      = [aws_security_group.fallback_proxy_sg.id]
  user_data_replace_on_change = true


  user_data = templatefile("${path.module}/user_data.sh", {
    haproxy_version = local.haproxy_version
    haproxy_config_content = templatefile("${path.module}/template/haproxy.cfg.tpl", {
      domain_name        = local.domain_name
      haproxy_stats_port = local.haproxy_stats_port
    })
    rsyslog_config_content   = templatefile("${path.module}/template/rsyslog_haproxy.conf.tpl", {})
    logrotate_config_content = templatefile("${path.module}/template/logrotate_haproxy.conf.tpl", {})
    sysctl_config_content    = templatefile("${path.module}/template/sysctl.conf.tpl", {})
  })

  tags = {
    Name = "${local.service_name}-fallback-proxy"
  }
}

# Create a target group for the fallback reverse proxy
resource "aws_lb_target_group" "fallback_proxy_tg" {
  name                 = "${local.service_name}-fallback"
  port                 = 80
  protocol             = "HTTP"
  vpc_id               = local.vpc_id
  target_type          = "instance"
  deregistration_delay = 120

  health_check {
    path                = "/chat/health"
    interval            = 10
    timeout             = 2
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_lb_target_group_attachment" "fallback_proxy_instance_attach_https" {
  target_group_arn = aws_lb_target_group.fallback_proxy_tg.arn
  target_id        = aws_instance.fallback_proxy.id
  port             = 443
}
