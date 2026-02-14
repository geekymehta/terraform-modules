resource "aws_ecs_task_definition" "ecs_task" {
  family                   = local.service_name
  network_mode             = "bridge"
  requires_compatibilities = ["EC2"]
  cpu                      = local.total_task_cpu
  memory                   = local.total_task_memory
  # Keep the existing roles used by the application.
  # - task_role_arn: app/runtime permissions (plus optional AMP RemoteWrite policy when sidecar enabled)
  # - execution_role_arn: ECS agent permissions (pull images, fetch Secrets Manager env vars, etc)
  task_role_arn      = aws_iam_role.task_role.arn
  execution_role_arn = var.ecs_task_execution_role_arn
  track_latest       = true # Track the latest task definition revision

  container_definitions = jsonencode(
    concat(
      var.log_router_enabled ? [
        {
          name      = "log_router"
          image     = "public.ecr.aws/aws-observability/aws-for-fluent-bit:stable"
          essential = false
          cpu       = var.log_router_cpu
          memory    = var.log_router_memory
          firelensConfiguration = {
            type = "fluentbit"
            options = {
              enable-ecs-log-metadata = "true"
            }
          }
          logConfiguration = {
            logDriver = "awslogs"
            options = {
              awslogs-group         = "/ecs/${local.service_name}"
              awslogs-region        = data.aws_region.current.name
              awslogs-stream-prefix = "firelens"
              awslogs-create-group  = "true"
            }
          }
          environment = [
            { name = "FLB_LOG_LEVEL", value = "debug" }
          ]
        }
      ] : [],

      [
        merge(
          {
            name        = local.service_name
            image       = "${var.image_repository_url}:${local.image_tag}"
            cpu         = local.task_cpu
            memory      = local.task_memory
            stopTimeout = 300 # Match deregistration delay for graceful shutdown
            portMappings = var.disable_load_balancer ? [] : [{
              containerPort = var.container_port
              hostPort      = 0 # Dynamic port mapping
              protocol      = "tcp"
            }]
            essential = true

            environment = [
              for key, value in var.environment_variables : {
                name  = key
                value = value
              }
            ]
            secrets = [
              for name, json_key in var.secret_environment_variables : {
                name      = name
                valueFrom = "${var.secrets_manager_secret_arn}:${json_key}::"
              }
            ]
          },

          // Set dependsOn and logConfiguration consistently to avoid type mismatch
          {
            dependsOn = var.log_router_enabled ? [{
              containerName = "log_router"
              condition     = "START"
            }] : []

            logConfiguration = var.log_router_enabled ? {
              logDriver = "awsfirelens"
              options = {
                Name        = "http"
                Host        = var.axiom_domain
                URI         = "/v1/datasets/orgname-ecs-logs-${local.node_env}/ingest"
                Port        = "443"
                tls         = "on"
                format      = "json"
                Header      = "Authorization Bearer ${var.axiom_token}"
                retry_limit = "2"
              }
              } : {
              logDriver = "awslogs"
              options = {
                awslogs-group         = "/ecs/${local.service_name}"
                awslogs-region        = data.aws_region.current.name
                awslogs-stream-prefix = "ecs"
                awslogs-create-group  = "true"
              }
            }
          },

          var.enable_container_healthcheck ? {
            healthCheck = {
              command     = var.container_healthcheck_command
              interval    = var.container_healthcheck_interval
              timeout     = var.container_healthcheck_timeout
              retries     = var.container_healthcheck_retries
              startPeriod = var.container_healthcheck_start_period
            }
          } : {}
        )
      ],

      local.enable_amp_metrics_sidecar ? [
        {
          name      = "prometheus-agent"
          image     = var.prometheus_agent_image
          essential = false
          cpu       = var.prometheus_agent_cpu
          memory    = var.prometheus_agent_memory

          # Bridge network mode: create /etc/hosts entry for the app container as `app`
          # so Prometheus can scrape `app:${var.container_port}/metrics`.
          links = ["${local.service_name}:app"]

          # Render config at container start so updates don't depend on EC2 user-data.
          entryPoint = ["/bin/sh", "-c"]
          command = [
            "INSTANCE_ID=$(hostname) && printf '%s' \"$PROMETHEUS_CONFIG\" | sed \"s|__P8S_INSTANCE__|$INSTANCE_ID|g\" > /tmp/prometheus.yml && exec /bin/prometheus --agent --config.file=/tmp/prometheus.yml --storage.agent.path=/prometheus --web.listen-address=:9090 --log.level=info"
          ]

          environment = [
            {
              name  = "PROMETHEUS_CONFIG"
              value = local.prometheus_agent_config
            }
          ]

          dependsOn = [{
            containerName = local.service_name
            condition     = "START"
          }]

          healthCheck = {
            command     = ["CMD-SHELL", "(curl -sf http://127.0.0.1:9090/-/healthy || wget -qO- http://127.0.0.1:9090/-/healthy) >/dev/null 2>&1 || exit 1"]
            interval    = 30
            timeout     = 5
            retries     = 3
            startPeriod = 15
          }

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
      ] : []
    )
  )

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = "ARM64"
  }


  lifecycle {
    create_before_destroy = true
  }
}
