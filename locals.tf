locals {
  # Load monitoring configuration
  monitoring_config_raw = yamldecode(file("${path.module}/monitoring_config.yaml"))

  # Extract Typesense monitoring config
  monitoring_typesense_raw      = lookup(lookup(local.monitoring_config_raw, "targets", {}), "typesense", {})
  monitoring_typesense_config   = lookup(local.monitoring_typesense_raw, "environments", {})
  monitoring_typesense_advanced = lookup(local.monitoring_typesense_raw, "advanced", {})

  # Discover all per-service YAML files under services/
  service_definition_files = fileset(path.module, "microservice_configs/*.yaml")

  # Decode each file and collect their microservices maps
  service_definition_maps = [
    for relpath in local.service_definition_files :
    yamldecode(file("${path.module}/${relpath}")).microservices
  ]

  # Merge microservices from all files into a single structure
  raw_service_definitions = {
    # Ensure consistent type by always passing at least two maps to merge
    microservices = merge({}, {}, [for m in local.service_definition_maps : m]...)
  }

  # Process the raw definitions to create a final, merged configuration for each service
  # based on the current Terraform workspace.
  # Only include services that have a configuration for the current workspace.
  merged_microservices = {
    for key, service in local.raw_service_definitions.microservices : key => merge(
      # 1. Start with the common parameters (everything except the 'environments' block)
      { for k, v in service : k => v if k != "environments" },

      # 2. Merge (and override) with the parameters for the current workspace.
      lookup(service.environments, terraform.workspace, {})
    )
    # Only include this service if it has a configuration for the current workspace
    if contains(keys(service.environments), terraform.workspace)
  }

  # Create a list of all microservice capacity provider names for the ecs_cluster module
  external_capacity_provider_names = [
    for service in local.merged_microservices : "${service.service_name_prefix}-${terraform.workspace}"
  ]

  # Map service names to their corresponding image repository URLs
  # Defaults to ECR for most services, but can specify external repositories (e.g., Docker Hub)
  service_image_repository_urls = {
    embedding = var.embedding_image_repository_url
  }

  # Map service names to their corresponding image tag variables
  service_image_tags = {
    chat             = var.chat_image_tag
    orgname_platform = var.orgname_platform_image_tag
    websocket        = var.websocket_image_tag
    embedding        = var.embedding_image_tag
    kinesis_consumer = var.kinesis_consumer_image_tag
  }
}
