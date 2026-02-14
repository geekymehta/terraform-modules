output "chat_configuration_arn" {
  description = "The ARN of the AWS Chatbot Slack channel configuration"
  value       = aws_chatbot_slack_channel_configuration.slack_bot_notifications.chat_configuration_arn
}

output "sns_topic_subscriptions" {
  description = "The SNS topic subscriptions created for AWS Chatbot"
  value       = aws_sns_topic_subscription.chatbot_subscriptions
}
