# Amazon Managed Prometheus (AMP) Module

This module creates an Amazon Managed Service for Prometheus workspace for monitoring and metrics collection.

## Important

**This module only deploys in the production environment.** It will not create resources in dev or uat workspaces.

## Usage

This module is automatically included in the main infrastructure when deploying to production:

```bash
terraform workspace select prod
terraform apply
```

Or using the management script:

```bash
./manage_infra.sh -e prod -o deploy -ci
```

## Module Configuration

The module is configured in `/main.tf`:

```hcl
module "amp" {
  count  = terraform.workspace == "prod" ? 1 : 0
  source = "./amp"

  service_name_prefix = var.service_name_prefix
}
```

## Resources Created

When deployed to production, this module creates:

1. **Amazon Managed Prometheus Workspace** - Main Prometheus workspace for metrics collection

## Accessing the Workspace

After deployment, you can retrieve the workspace information:

```bash
terraform output
```

Key outputs:
- `workspace_id` - The ID of the Prometheus workspace
- `prometheus_endpoint` - The endpoint URL for querying and remote write

## Optional Features

### Enable Alert Manager

```hcl
module "amp" {
  count  = terraform.workspace == "prod" ? 1 : 0
  source = "./amp"

  service_name_prefix = var.service_name_prefix
  
  enable_alert_manager     = true
  alert_manager_definition = file("${path.module}/amp/alertmanager.yml")
}
```

### Add Prometheus Rules

```hcl
module "amp" {
  count  = terraform.workspace == "prod" ? 1 : 0
  source = "./amp"

  service_name_prefix = var.service_name_prefix
  
  rule_group_namespaces = {
    "app-rules" = file("${path.module}/amp/rules/app-rules.yml")
  }
}
```

## Integration with Applications

To send metrics from your applications to AMP:

1. Configure your Prometheus agent with the remote write URL (from `prometheus_endpoint` output)
2. Set up AWS IAM authentication for your application
3. Use AWS SigV4 authentication when pushing metrics

Example remote write configuration:

```yaml
remote_write:
  - url: <prometheus_endpoint>api/v1/remote_write
    sigv4:
      region: us-east-1
```

## Documentation

For detailed documentation, see [docs/amp.md](../docs/amp.md)

## Variables

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| service_name_prefix | Prefix for the service name | string | - | yes |
| enable_alert_manager | Enable Alert Manager | bool | false | no |
| alert_manager_definition | Alert Manager config YAML | string | "" | no |
| rule_group_namespaces | Prometheus rules map | map(string) | {} | no |

## Outputs

| Name | Description |
|------|-------------|
| workspace_id | Prometheus workspace ID |
| workspace_arn | Prometheus workspace ARN |
| prometheus_endpoint | Prometheus endpoint URL |
| workspace_name | Prometheus workspace name |

