variable "github_repo" {
  description = "GitHub repository in format 'owner/repo'"
  type        = string
  default     = "orgname-AI/orgname-backend-infrastructure"
}

variable "environment" {
  description = "Current environment (dev/prod)"
  type        = string
}
