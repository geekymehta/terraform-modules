variable "service_name_prefix" {
  description = "Prefix for the service name"
  type        = string
}

variable "slack_channel_id" {
  description = "The ID of the Slack channel where notifications will be sent."
  type        = string
  default     = "C09ED2E2QRZ"
}

variable "slack_team_id" {
  description = "The Slack Team ID, obtained after authorizing AWS Chatbot in the AWS console."
  type        = string
  default     = "T05MPB13D43"
}

variable "ecs_alarms_sns_topic_arn" {
  description = "SNS topic ARN for ECS alarms"
  type        = string
  default     = ""
}
