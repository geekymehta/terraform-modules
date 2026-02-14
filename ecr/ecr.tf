// Create an ECR repository
resource "aws_ecr_repository" "ecr_repo" {
  name                 = local.service_name
  image_tag_mutability = "MUTABLE"
}

// lifecycle policy for ecr images retention
resource "aws_ecr_lifecycle_policy" "ecr_policy" {
  repository = aws_ecr_repository.ecr_repo.name

  policy = jsonencode({
    rules = [
      // Rule 1: Keep last 5 express app images
      {
        rulePriority = 1
        description  = "Keep last 10 express app images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = [local.express_image_prefix]
          countType     = "imageCountMoreThan"
          countNumber   = 10
        }
        action = {
          type = "expire"
        }
      },
      // Rule 2: Keep last 5 kinesis consumer images (most specific)
      {
        rulePriority = 2
        description  = "Keep last 5 kinesis consumer images"
        selection = {
          tagStatus     = "tagged"
          tagPrefixList = [local.kinesis_consumer_image_prefix]
          countType     = "imageCountMoreThan"
          countNumber   = 5
        }
        action = {
          type = "expire"
        }
      },
      // Rule 3: Expire untagged images older than 1 day
      {
        rulePriority = 3
        description  = "Expire untagged images older than 5 day"
        selection = {
          tagStatus   = "untagged"
          countType   = "sinceImagePushed"
          countUnit   = "days"
          countNumber = 5
        }
        action = {
          type = "expire"
        }
      },
      // Rule 4: Catch-all - expire any other tagged images beyond 10
      {
        rulePriority = 4
        description  = "Keep max 10 other images"
        selection = {
          tagStatus   = "any"
          countType   = "imageCountMoreThan"
          countNumber = 10
        }
        action = {
          type = "expire"
        }
      }
    ]
  })
}
