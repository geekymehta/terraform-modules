# Try to fetch the stack - continue even if it doesn't exist
data "aws_cloudformation_stack" "serverless_infra_stack_check" {
  count = 1
  name  = "appname-infra-${local.environment}"
}

# Only attempt to get the detailed stack info if it exists
data "aws_cloudformation_stack" "dynamodb_stack" {
  count = local.stack_exists ? 1 : 0
  name  = "appname-infra-${local.environment}"
}

output "dynamodb_alarms_topic_arn" {
  value = local.ddb_sns_topic_arn
}

output "combined_sns_topics" {
  value = local.combined_sns_topics
}
