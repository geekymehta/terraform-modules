## ECR Module

This Terraform module creates an Amazon Elastic Container Registry (ECR) repository.

### Prerequisites

- Remote terraform backend for centralized state management (to be deployed using manage_backend.sh) 
- AWS credentials configured for Terraform.

### Configuration Steps

1.  **Define Variables:**
    *   `ecr_repository_name`: The name for the ECR repository.
    *   `image_tag_mutability` (optional, defaults to `MUTABLE`): Set to `MUTABLE` to let image tags from being overwritten.
    *   `scan_on_push` (optional, defaults to `true`): Enable or disable image scanning on push.

2.  **Deploy Module:** Apply the Terraform configuration to create the ECR repository.

### Image Lifecycle Management

This module automatically configures a lifecycle policy to manage repository storage costs and maintain repository hygiene:

#### Default Lifecycle Policy
*   **Rule:** Expire images when more than 10 images exist in the repository
*   **Priority:** 1 (highest priority)
*   **Selection:** Applies to all images (`tagStatus: "any"`)
*   **Action:** Automatically deletes the oldest images when the count exceeds 10
