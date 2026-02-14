resource "aws_prometheus_workspace" "main" {
  alias = local.workspace_name

  tags = {
    Name        = local.workspace_name
    Environment = local.environment
    ManagedBy   = "Terraform"
  }
}

# Optional: Alert Manager Definition
resource "aws_prometheus_alert_manager_definition" "main" {
  count = var.enable_alert_manager ? 1 : 0

  workspace_id = aws_prometheus_workspace.main.id
  definition   = var.alert_manager_definition
}

# Optional: Rule Group Namespace for recording and alerting rules
resource "aws_prometheus_rule_group_namespace" "main" {
  for_each = var.rule_group_namespaces

  workspace_id = aws_prometheus_workspace.main.id
  name         = each.key
  data         = each.value
}

