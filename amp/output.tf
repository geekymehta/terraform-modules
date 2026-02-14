output "workspace_id" {
  description = "The ID of the Prometheus workspace"
  value       = aws_prometheus_workspace.main.id
}

output "workspace_arn" {
  description = "The ARN of the Prometheus workspace"
  value       = aws_prometheus_workspace.main.arn
}

output "prometheus_endpoint" {
  description = "The Prometheus endpoint URL for querying"
  value       = aws_prometheus_workspace.main.prometheus_endpoint
}

output "workspace_name" {
  description = "The name of the Prometheus workspace"
  value       = local.workspace_name
}

