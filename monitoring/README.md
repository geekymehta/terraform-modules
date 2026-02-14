# Monitoring Module

This module deploys a dedicated ECS service for monitoring external services using Prometheus exporters.

## Architecture

The module creates:
- **ECS Task** with two containers:
  - Service-specific Prometheus Exporter (e.g., typesense-exporter)
  - Prometheus Agent (runs in agent mode, pushes to AMP)
- **ECS Service** without ALB (monitoring service, no HTTP traffic)
- **Capacity Provider** and Auto Scaling Group
- **IAM Permissions** for AMP remote write
- **CloudWatch Alarms** (optional)

## Usage

### Example: Monitoring with Typesense Exporter

```hcl
module "monitoring" {
  source = "./monitoring"

  service_name_prefix     = "monitoring"
  ecs_cluster_name_prefix = var.service_name_prefix
  
  # Target configuration (example: Typesense)
  typesense_hosts                = ["node1.a1.typesense.net", "node2.a1.typesense.net"]
  typesense_api_key_secret_name  = "TYPESENSE_API_KEY"
  
  # AMP configuration
  amp_workspace_id = module.amp[0].workspace_id
  
  # Shared infrastructure
  vpc_id                      = module.ecs_cluster.vpc_id
  all_azs_subnets            = module.ecs_cluster.all_azs_subnets
  ecs_task_execution_role_arn = module.ecs_cluster.ecs_task_execution_role_arn
  iam_instance_profile_name   = module.ecs_cluster.iam_instance_profile_name
  ecs_sg_id                   = module.ecs_cluster.ecs_sg_id
  ecs_alarms_sns_topic_arn    = module.ecs_cluster.ecs_alarms_sns_topic_arn
  secrets_manager_secret_arn  = data.aws_secretsmanager_secret.secrets_metadate.arn
  
  # Optional overrides
  desired_task_count      = 1
  enable_task_count_alarm = true
}
```

## Key Differences from Microservice Module

This module is **simpler** because:
- ❌ No ALB integration
- ❌ No target groups or listener rules
- ❌ No DNS/certificate management
- ❌ No autoscaling policies (static 1 task)
- ✅ Just containers + Prometheus config

## Configuration

Edit `monitoring_config.yaml` to customize per environment and target.

### Future: Other Monitoring Targets

This module is **generic** and can be reused for:
- Redis (using `redis_exporter`)
- ElasticSearch (using `elasticsearch_exporter`)
- PostgreSQL (using `postgres_exporter`)
- Any service with a Prometheus exporter

Just configure the appropriate exporter container!

## Outputs

- `service_name` - ECS service name
- `service_arn` - ECS service ARN
- `capacity_provider_name` - Capacity provider name
- `autoscaling_group_name` - ASG name

