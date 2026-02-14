# GitHub OIDC Provider for AWS
data "aws_caller_identity" "current" {}

# Use existing GitHub OIDC Identity Provider
data "aws_iam_openid_connect_provider" "github" {
  url = "https://token.actions.githubusercontent.com"
}

# IAM Role for GitHub Actions - Single role for all environments
resource "aws_iam_role" "github_actions" {
  name = "github-actions-OIDC-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Principal = {
          Federated = data.aws_iam_openid_connect_provider.github.arn
        }
        Action = "sts:AssumeRoleWithWebIdentity"
        Condition = {
          StringEquals = {
            "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          }
          StringLike = {
            "token.actions.githubusercontent.com:sub" = "repo:${var.github_repo}:*"
          }
        }
      }
    ]
  })

  tags = {
    Name        = "github-actions-terraform-role"
    Environment = var.environment
    Purpose     = "GitHub Actions Terraform"
  }
}

# IAM Policy for GitHub Actions - Single policy for all environments
resource "aws_iam_role_policy" "github_actions" {
  name = "github-actions-terraform-policy"
  role = aws_iam_role.github_actions.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          # Terraform State Management
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket",
          "s3:GetBucketPolicy",
          "s3:GetBucketVersioning",
          "s3:GetBucketAcl",
          "s3:GetBucketLocation",
          "s3:GetBucketLogging",
          "s3:GetBucketNotification",
          "s3:GetBucketPolicyStatus",
          "s3:GetBucketPublicAccessBlock",
          "s3:GetBucketRequestPayment",
          "s3:GetBucketTagging",
          "s3:GetBucketWebsite",
          "s3:GetLifecycleConfiguration",
          "s3:GetReplicationConfiguration",
          "dynamodb:GetItem",
          "dynamodb:PutItem",
          "dynamodb:DeleteItem",
          "dynamodb:DescribeTable",
          "dynamodb:DescribeContinuousBackups",
          "dynamodb:DescribeTimeToLive",
          "dynamodb:ListTables",
          "dynamodb:ListTagsOfResource",
          # AWS Resource Read Access
          "ec2:Describe*",
          "ecs:Describe*",
          "ecs:List*",
          "ecs:DeleteCapacityProvider",
          "ecs:DeregisterTaskDefinition",
          "ecs:RegisterTaskDefinition",
          "ecs:UpdateService",
          "ecs:DeleteService",
          "ecs:UpdateCluster",
          "ecr:Describe*",
          "ecr:List*",
          "ecr:Get*",
          "elasticloadbalancing:Describe*",
          "elasticloadbalancing:Get*",
          "cloudwatch:Describe*",
          "cloudwatch:Get*",
          "cloudwatch:List*",
          "cloudwatch:DeleteAlarms",
          "iam:Get*",
          "iam:List*",
          "iam:PassRole",
          "iam:PutRolePolicy",
          "iam:AttachRolePolicy",
          "secretsmanager:GetSecretValue",
          "secretsmanager:DescribeSecret",
          "secretsmanager:GetResourcePolicy",
          "secretsmanager:ListSecrets",
          "secretsmanager:ListSecretVersionIds",
          "route53:List*",
          "route53:Get*",
          "acm:Describe*",
          "acm:List*",
          "lambda:Get*",
          "lambda:List*",
          "apigateway:GET",
          "logs:Describe*",
          "logs:Get*",
          "logs:List*",
          "kms:Describe*",
          "kms:List*",
          "kms:Get*",
          # Auto Scaling permissions
          "autoscaling:Describe*",
          "autoscaling:UpdateAutoScalingGroup",
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:DescribeAutoScalingInstances",
          "autoscaling:DescribeLaunchConfigurations",
          "autoscaling:DescribeLifecycleHooks",
          "autoscaling:DescribePolicies",
          "autoscaling:DescribeScalingActivities",
          "autoscaling:DescribeScalingProcessTypes",
          "autoscaling:DescribeScheduledActions",
          "autoscaling:DescribeTags",
          "autoscaling:DescribeTerminationPolicyTypes",
          "autoscaling:DeleteLifecycleHook",
          "autoscaling:DeleteAutoScalingGroup",
          "ec2:DeleteLaunchTemplate",
          # Application Auto Scaling permissions
          "application-autoscaling:Describe*",
          "application-autoscaling:DescribeScalableTargets",
          "application-autoscaling:DescribeScalingPolicies",
          "application-autoscaling:DescribeScalingActivities",
          "application-autoscaling:DescribeScheduledActions",
          "application-autoscaling:ListTagsForResource",
          "application-autoscaling:DeleteScalingPolicy",
          "ecs:PutClusterCapacityProviders",
          "application-autoscaling:DeregisterScalableTarget",
          # CloudFormation permissions
          "cloudformation:Describe*",
          "cloudformation:DescribeStacks",
          "cloudformation:DescribeStackEvents",
          "cloudformation:DescribeStackResources",
          "cloudformation:DescribeStackSet",
          "cloudformation:DescribeStackSetOperation",
          "cloudformation:List*",
          "cloudformation:Get*",
          # SNS permissions
          "sns:GetTopicAttributes",
          "sns:ListTopics",
          "sns:ListSubscriptions",
          "sns:ListSubscriptionsByTopic",
          "sns:GetSubscriptionAttributes",
          "sns:ListTagsForResource",
          # Chatbot permissions
          "chatbot:DescribeSlackChannelConfigurations",
          # wafv2 permissions
          "wafv2:GetWebACL",
          "wafv2:GetWebACLForResource",
          "elasticloadbalancing:CreateRule",
          "acm:DeleteCertificate",
          "ec2:CreateLaunchTemplateVersion",
          "elasticloadbalancing:ModifyTargetGroupAttributes"
        ]
        Resource = "*"
      }
    ]
  })
}

# Output the role ARN for GitHub secrets
output "github_actions_role_arn" {
  description = "ARN of the IAM role for GitHub Actions"
  value       = aws_iam_role.github_actions.arn
}

output "github_oidc_provider_arn" {
  description = "ARN of the GitHub OIDC provider"
  value       = data.aws_iam_openid_connect_provider.github.arn
}
