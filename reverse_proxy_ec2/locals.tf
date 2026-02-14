locals {
  environment  = terraform.workspace
  service_name = "${var.service_name_prefix}-${local.environment}"

  vpc_id = {
    dev  = "vpc-c0151fba"
    uat  = "vpc-c0151fba"
    prod = "vpc-aac607d7"
  }[local.environment]

  instance_type = {
    dev  = "t4g.small"
    uat  = "t4g.small"
    prod = "t4g.medium"
  }[local.environment]

  domain_name = {
    dev  = "dev.api.com"
    uat  = "uat.api.com"
    prod = "prod.api.com"
  }[local.environment]

  haproxy_version = {
    dev  = "2.9.0"
    uat  = "2.9.0"
    prod = "2.9.0"
  }[local.environment]

  haproxy_stats_port = 7001
}
