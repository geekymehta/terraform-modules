
# Local values to handle environment-specific configurations
# Each environment has a dedicated ECR repository which will be used to store the images for all the services
locals {
  environment  = terraform.workspace
  service_name = "${var.service_name_prefix}-${local.environment}"

  express_image_prefix = {
    dev  = "dev_v"
    uat  = "uat_v"
    prod = "v"
  }[local.environment]

  kinesis_consumer_image_prefix = {
    dev  = "kinesis_consumer-dev_v"
    uat  = "kinesis_consumer-uat_v"
    prod = "kinesis_consumer-v"
  }[local.environment]
}