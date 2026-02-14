locals {
  environment  = terraform.workspace
  service_name = "${var.service_name_prefix}-${local.environment}"

  stack_exists = try(
    length(data.aws_cloudformation_stack.serverless_infra_stack_check[0].id) > 0,
    false
  )

  # Check if the dynamodb sns arn export exists by looking for it in the stack outputs
  export_exists = local.stack_exists && try(
    contains(keys(data.aws_cloudformation_stack.serverless_infra_stack_check[0].outputs), "DynamoDBAlarmSNSTopicArn"),
    false
  )

  ddb_sns_topic_arn = local.export_exists ? data.aws_cloudformation_stack.dynamodb_stack[0].outputs["DynamoDBAlarmSNSTopicArn"] : null

  # Combined SNS topics
  combined_sns_topics = compact([
    var.ecs_alarms_sns_topic_arn,
    local.ddb_sns_topic_arn
  ])
}