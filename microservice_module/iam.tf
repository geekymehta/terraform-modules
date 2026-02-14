# =============================================================================
# Service-Specific IAM Task Role
# =============================================================================
# Each microservice gets its own task role. This role is assumed by the
# container application to access AWS resources (DynamoDB, S3, Kinesis, etc.)
#
# This is DIFFERENT from the execution_role which is used by the ECS agent
# to pull images and push logs.
# =============================================================================

# Fetch the base policy directly (avoids import/export between modules)
# This policy is created by serverless_infra.yml stack in appname-backend
data "aws_iam_policy" "appname_infra_managed_policy" {
  name = "appname-infra-managed-policy-${local.environment}"
}

resource "aws_iam_role" "task_role" {
  name = "${local.service_name}-task-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Service     = local.service_name
    Environment = local.environment
    ManagedBy   = "terraform"
  }
}

# Attach the shared base policy, this is the same policy used in appname backend
# This is the same policy currently attached to ecs_task_execution_role
resource "aws_iam_role_policy_attachment" "task_role_base_policy" {
  role       = aws_iam_role.task_role.name
  policy_arn = data.aws_iam_policy.appname_infra_managed_policy.arn
}

# Attach AWS managed policies (e.g., CloudWatchFullAccessV2)
resource "aws_iam_role_policy_attachment" "task_role_managed_policies" {
  for_each = toset(var.managed_policy_arns)

  role       = aws_iam_role.task_role.name
  policy_arn = each.value
}

# Service-specific inline policy (only created if custom_iam_policy_file_name is provided)
# The policy file should be stored in microservice_configs/custom_iam_policies/
# Use .json.tpl extension for template files, .json for static files
resource "aws_iam_role_policy" "task_role_custom_policy" {
  count = var.custom_iam_policy_file_name != "" ? 1 : 0

  name = "${local.service_name}-custom-policy"
  role = aws_iam_role.task_role.id

  # Use templatefile() for .tpl files, file() for static .json files
  policy = endswith(var.custom_iam_policy_file_name, ".tpl") ? templatefile(
    "${path.module}/../microservice_configs/custom_iam_policies/${var.custom_iam_policy_file_name}",
    {
      account_id  = data.aws_caller_identity.current.account_id
      region      = data.aws_region.current.name
      environment = local.environment
    }
  ) : file("${path.module}/../microservice_configs/custom_iam_policies/${var.custom_iam_policy_file_name}")
}
