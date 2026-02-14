/**
  * This Terraform configuration sets up AWS Chatbot to send notifications to a Slack channel
  * when alarms are triggered in an ECS cluster or Provisioned DynamoDB tables.
  * This bot is being used by
  * - ecs_cluster: defined in this repository, maintained through terraform.
  * - provisioned dynamodb tables: defined in this serverless-backend repository, maintained through serverless framework.
  */
resource "aws_chatbot_slack_channel_configuration" "slack_bot_notifications" {
  configuration_name = "${local.service_name}-aws-slack-chatbot"
  iam_role_arn       = aws_iam_role.chatbot_iam_role.arn
  slack_channel_id   = var.slack_channel_id
  slack_team_id      = var.slack_team_id
  sns_topic_arns     = local.combined_sns_topics
  logging_level      = "INFO"
}

resource "aws_iam_role" "chatbot_iam_role" {
  name = "${local.service_name}-aws-slack-chatbot-sns-role"
  assume_role_policy = jsonencode({
    Version = "2012-10-17",
    Statement = [
      {
        Action = "sts:AssumeRole",
        Effect = "Allow",
        Principal = {
          Service = "chatbot.amazonaws.com"
        }
      }
    ]
  })
  tags = {
    Name = "AWS Chatbot SNS Role"
  }
}

resource "aws_iam_role_policy_attachment" "chatbot_sns_permissions" {
  role       = aws_iam_role.chatbot_iam_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSNSReadOnlyAccess"
}

resource "aws_sns_topic_subscription" "chatbot_subscriptions" {
  for_each = toset(local.combined_sns_topics)

  topic_arn = each.value
  protocol  = "https"
  endpoint  = "https://global.sns-api.chatbot.amazonaws.com"
}