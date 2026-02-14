resource "aws_sns_topic" "ecs_alarms_sns_topic" {
  name = "${local.service_name}-alarm-notifications"
}
