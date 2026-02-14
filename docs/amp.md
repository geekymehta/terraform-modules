## Amazon Managed Prometheus (AMP)

This Terraform module provisions Amazon Managed Service for Prometheus (AMP) for monitoring and metrics collection in the **production environment only**.

### Overview

Amazon Managed Service for Prometheus (AMP) is a fully managed Prometheus-compatible monitoring service that makes it easy to monitor and alert on operational metrics at scale.

### Features

- **Production-Only Deployment:** This module is configured to deploy only when the Terraform workspace is set to `prod`
- **Metrics Collection:** Prometheus-compatible metrics collection and storage
- **Alert Manager Support:** Optional Alert Manager configuration for alerting
- **Rule Group Namespaces:** Support for recording and alerting rules

### Configuration

The module is configured in `main.tf` with the following default settings:

```hcl
module "amp" {
  count  = terraform.workspace == "prod" ? 1 : 0
  source = "./amp"

  service_name_prefix = var.service_name_prefix
}
```

### Module Variables

| Variable | Description | Type | Default | Required |
|----------|-------------|------|---------|----------|
| `service_name_prefix` | Prefix for the service name | string | - | yes |
| `enable_alert_manager` | Enable Alert Manager for the Prometheus workspace | bool | `false` | no |
| `alert_manager_definition` | Alert Manager configuration definition in YAML format | string | `""` | no |
| `rule_group_namespaces` | Map of rule group namespaces (name => rule definition in YAML) | map(string) | `{}` | no |

### Outputs

| Output | Description |
|--------|-------------|
| `workspace_id` | The ID of the Prometheus workspace |
| `workspace_arn` | The ARN of the Prometheus workspace |
| `prometheus_endpoint` | The Prometheus endpoint URL for querying |
| `workspace_name` | The name of the Prometheus workspace |

### Deployment

#### Prerequisites

1. Ensure you have AWS credentials configured for the production environment
2. Ensure the Terraform workspace is set to `prod`

#### Deploy the Module

1. **Initialize Terraform (if needed):**
   ```bash
   terraform init
   ```

2. **Select the Production Workspace:**
   ```bash
   terraform workspace select prod
   ```

3. **Deploy using the management script:**
   ```bash
   chmod +x manage_infra.sh
   ./manage_infra.sh -e prod -o deploy -t amp -ci
   ```

   Or deploy all infrastructure including AMP:
   ```bash
   ./manage_infra.sh -e prod -o deploy -ci
   ```

### Configuring Alert Manager (Optional)

To enable Alert Manager, update the module configuration in `main.tf`:

```hcl
module "amp" {
  count  = terraform.workspace == "prod" ? 1 : 0
  source = "./amp"

  service_name_prefix = var.service_name_prefix
  
  # Enable Alert Manager
  enable_alert_manager     = true
  alert_manager_definition = file("${path.module}/amp/alertmanager.yml")
}
```

Create an Alert Manager configuration file at `amp/alertmanager.yml`:

```yaml
alertmanager_config: |
  route:
    receiver: 'default'
  receivers:
    - name: 'default'
      sns_configs:
        - topic_arn: arn:aws:sns:us-east-1:123456789012:my-alerts
```

### Adding Recording and Alerting Rules (Optional)

To add Prometheus recording or alerting rules, update the module configuration:

```hcl
module "amp" {
  count  = terraform.workspace == "prod" ? 1 : 0
  source = "./amp"

  service_name_prefix = var.service_name_prefix
  
  # Add rule groups
  rule_group_namespaces = {
    "app-rules" = file("${path.module}/amp/rules/app-rules.yml")
  }
}
```

Example rule file (`amp/rules/app-rules.yml`):

```yaml
groups:
  - name: example
    rules:
    - alert: HighErrorRate
      expr: rate(http_requests_total{status="500"}[5m]) > 0.05
      for: 10m
      labels:
        severity: critical
      annotations:
        summary: High error rate detected
```

### Integration with ECS

To scrape metrics from your ECS services, you'll need to configure Prometheus remote write in your ECS tasks. Add the following to your service configuration:

1. Deploy Prometheus as a sidecar or separate service in ECS
2. Configure remote write to send metrics to the AMP workspace endpoint (available as `module.amp[0].prometheus_endpoint` when deployed)

### Costs

Amazon Managed Prometheus charges based on:
- Metrics ingested (per metric sample)
- Metrics stored (per metric sample per month)
- Query samples processed

Refer to [AWS Pricing](https://aws.amazon.com/prometheus/pricing/) for current rates.

### Troubleshooting

**Issue:** Module not deploying
- **Solution:** Ensure you're in the `prod` workspace: `terraform workspace show`

**Issue:** Cannot access Prometheus endpoint
- **Solution:** Check IAM permissions and ensure your application has the necessary permissions to write/query metrics

### References

- [Amazon Managed Service for Prometheus Documentation](https://docs.aws.amazon.com/prometheus/)
- [Prometheus Documentation](https://prometheus.io/docs/)
- [AWS Terraform Provider - Prometheus Resources](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/prometheus_workspace)

