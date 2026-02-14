provider "aws" {
  region = var.aws_region
}

data "aws_caller_identity" "current" {}

# ECR repository data source - fetches from foundation stack
data "aws_ecr_repository" "main" {
  name = "${var.service_name_prefix}-${terraform.workspace}"
}

# Platform stack remote state
data "terraform_remote_state" "platform" {
  backend = "s3"

  config = {
    bucket  = "orgname-terraform-state-${terraform.workspace}"
    key     = "platform/terraform.tfstate"
    region  = "us-east-1"
    profile = terraform.workspace == "prod" ? "appname-prod" : "appname-dev"
  }

  workspace = terraform.workspace
}

data "aws_secretsmanager_secret" "secrets_metadate" {
  name = "appname/${var.node_env[terraform.workspace]}"
}

data "aws_secretsmanager_secret_version" "secret_value" {
  secret_id = data.aws_secretsmanager_secret.secrets_metadate.id
}

locals {
  secrets = jsondecode(data.aws_secretsmanager_secret_version.secret_value.secret_string)
}

output "namespace" {
  value = data.aws_secretsmanager_secret.secrets_metadate.name
}

terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "5.99.1"
    }
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "4.51.0"
    }
    axiom = {
      source  = "axiomhq/axiom"
      version = "1.4.4"
    }
    null = {
      source  = "hashicorp/null"
      version = "3.2.4"
    }
  }

  required_version = "1.14.3"
}

provider "axiom" {
  api_token = local.secrets["axiom-token"]
}

provider "cloudflare" {
  api_token = local.secrets.CLOUDFLARE_API_KEY
}
