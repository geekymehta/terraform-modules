locals {
  environment    = terraform.workspace
  workspace_name = "${var.service_name_prefix}-prometheus-${local.environment}"
}

