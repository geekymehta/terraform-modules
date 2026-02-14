locals {
  environment = terraform.workspace

  service_name       = "${var.service_name_prefix}-${local.environment}"
  service_name_short = length(local.service_name) > 32 ? substr(local.service_name, 0, 32) : local.service_name
  ecs_cluster_name   = "${var.ecs_cluster_name_prefix}-${local.environment}"
  ssh_key_pair_name  = local.ecs_cluster_name

  # Get compatible AZs for instance type
  compatible_azs = [
    for az in data.aws_availability_zones.available.names :
    az if contains(data.aws_ec2_instance_type_offerings.instance_type_offerings.locations, az)
  ]

  # Get compatible subnet IDs
  compatible_subnet_ids = [
    for subnet in var.all_azs_subnets :
    subnet.id if contains(local.compatible_azs, subnet.availability_zone)
  ]

  # AMP workspace endpoint
  amp_workspace_endpoint = "https://aps-workspaces.${data.aws_region.current.name}.amazonaws.com/workspaces/${var.amp_workspace_id}/"

  # Prometheus agent configuration
  prometheus_config = templatefile("${path.module}/templates/prometheus-agent.yml.tpl", {
    scrape_interval       = var.scrape_interval
    remote_write_interval = var.remote_write_interval
    cluster_name          = local.ecs_cluster_name
    environment           = local.environment
    service_name          = local.service_name
    amp_remote_write_url  = "${local.amp_workspace_endpoint}api/v1/remote_write"
    aws_region            = data.aws_region.current.name
    exporter_port         = var.exporter_port
  })
}

