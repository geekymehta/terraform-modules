resource "aws_ecs_task_definition" "prometheus_task" {
  family                   = local.service_name
  network_mode             = "bridge"
  requires_compatibilities = ["EC2"]
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  task_role_arn            = var.ecs_task_execution_role_arn
  execution_role_arn       = var.ecs_task_execution_role_arn
  track_latest             = true

  container_definitions = jsonencode([
    # Typesense Prometheus exporter container
    {
      name      = "typesense-exporter"
      image     = var.exporter_image
      essential = true
      cpu       = var.exporter_cpu
      memory    = var.exporter_memory

      # No command needed - uses default CMD from image
      # Exporter reads all config from environment variables

      portMappings = [{
        containerPort = var.exporter_port
        hostPort      = 0 # Dynamic port mapping
        protocol      = "tcp"
      }]

      environment = [
        {
          name = "TYPESENSE_HOST"
          # New exporter supports multiple hosts via comma-separated TYPESENSE_HOST
          # Example: "ts-a,ts-b:8109"
          value = length(var.typesense_hosts) > 0 ? join(",", var.typesense_hosts) : var.typesense_host
        },
        {
          name  = "TYPESENSE_PORT"
          value = var.typesense_port
        },
        {
          name  = "TYPESENSE_PROTOCOL"
          value = var.typesense_protocol
        },
        # Enable verbose logging for Rust exporters (safe even if ignored)
        {
          name  = "RUST_LOG"
          value = "debug"
        },
        {
          name  = "RUST_BACKTRACE"
          value = "1"
        }
      ]

      secrets = [
        {
          name      = "TYPESENSE_API_KEY"
          valueFrom = "${var.secrets_manager_secret_arn}:${var.typesense_api_key_secret_name}::"
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = "/ecs/${local.service_name}/typesense-exporter"
          awslogs-region        = data.aws_region.current.name
          awslogs-stream-prefix = "exporter"
          awslogs-create-group  = "true"
        }
      }
    },

    # Prometheus agent container
    {
      name      = "prometheus-agent"
      image     = "prom/prometheus:latest"
      essential = true
      cpu       = var.prometheus_agent_cpu
      memory    = var.prometheus_agent_memory

      # Bridge network mode: create /etc/hosts entry for the exporter container
      # so Prometheus can scrape `typesense-exporter:${var.exporter_port}`.
      links = ["typesense-exporter"]

      # Render config at container start so updates don't depend on EC2 user-data.
      entryPoint = ["/bin/sh", "-c"]
      command = [
        "printf '%s' \"$PROMETHEUS_CONFIG\" > /tmp/prometheus.yml && exec /bin/prometheus --agent --config.file=/tmp/prometheus.yml --storage.agent.path=/prometheus --web.listen-address=:9090 --log.level=debug"
      ]

      environment = [
        {
          name  = "PROMETHEUS_CONFIG"
          value = local.prometheus_config
        }
      ]

      portMappings = [{
        containerPort = 9090
        hostPort      = 0 # Dynamic port mapping
        protocol      = "tcp"
      }]

      dependsOn = [{
        containerName = "typesense-exporter"
        condition     = "START"
      }]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = "/ecs/${local.service_name}/prometheus-agent"
          awslogs-region        = data.aws_region.current.name
          awslogs-stream-prefix = "agent"
          awslogs-create-group  = "true"
        }
      }
    }
  ])

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "ARM64"
  }

  lifecycle {
    create_before_destroy = true
  }
}

