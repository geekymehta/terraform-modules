resource "aws_iam_role" "ecs_task_execution_role" {
  name = "${local.service_name}-ecs-task-execution-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Principal = {
          Service = "ecs-tasks.amazonaws.com"
        }
        Effect = "Allow"
        Sid    = ""
      },
    ]
  })
}

data "aws_iam_policy" "appname_infra_managed_policy" {
  name = "appname-infra-managed-policy-${local.node_env}"
}

resource "aws_iam_role_policy_attachment" "ecs_policies" {
  for_each = {
    appname_infra_policy      = data.aws_iam_policy.appname_infra_managed_policy.arn                    //appname infrastructure managed policy (created by serverless_infra.yml stack in appname-backend outside Terraform)
    ecs_task_execution_policy = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy" //Needed By ECS to pull image from ECR
    cloudwatch_agent_policy   = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"                   //For sending container related metrics to CloudWatch
  }

  role       = aws_iam_role.ecs_task_execution_role.name
  policy_arn = each.value
}

resource "aws_iam_role" "ecs_instance_role" {
  name = "${local.service_name}-ecs-instance-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "ecs_instance_role_policy" {
  role       = aws_iam_role.ecs_instance_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonEC2ContainerServiceforEC2Role"
}

resource "aws_iam_instance_profile" "ecs_instance_profile" {
  name = "${local.service_name}-ecs-instance-profile"
  role = aws_iam_role.ecs_instance_role.name
}
