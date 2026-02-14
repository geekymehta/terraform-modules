#!/bin/bash

# DESCRIPTION: This script manages the infrastructure of an ECS Cluster. It supports operations like deploying and destroying AWS resources using Terraform, including ECR, ECS Cluster, ALB HTTPS Listener, and axiom alarms.

# USAGE:
#   ./manage_infra.sh [options]
#
# OPTIONS:
#   -e, --environment       Select the environment (dev, prod, uat, custom)
#   -o, --operation         Select operation (deploy, destroy)
#   -t, --target            Select target (ecr, ecs_cluster, alb_https_listener, aws_chatbot, github_oidc)
#   -it, --image-tag        Specify the image tag (used for ECS deployment)
#   -ci, --auto-approve     Approve all confirmation prompts automatically
#   -p, --plan              Show the plan without applying changes

# STRUCTURE:
#   - Color codes: Defines color codes for logging messages.
#   - Variables: Defines various variables used throughout the script.
#   - Functions:
#     - check_github_token_access: Verifies GitHub token access to the repository.
#     - prompt_choice: Prompts the user to select an option from a list.
#     - usage: Displays usage information for the script.
#     - log: Logs messages with different severity levels.
#     - error_exit: Logs an error message and exits the script.
#     - get_ecr_repo_name: Returns the ECR repository name based on the environment, appname-server-<stage>.
#     - check_for_requirements: Checks for required dependencies.
#     - get_branch_name: Returns the branch name based on the environment.
#     - retry: Retries a command 3 times.
#     - select_environment: Prompts the user to select an environment.
#     - get_aws_profile: Returns the AWS profile based on the environment.
#     - ensure_aws_sso_session: Ensures an active AWS SSO session.
#     - delete_ecr_images: Deletes all images in an ECR repository.
#     - fetch_ecr_image_tags: Fetches image tags from an ECR repository.
#     - check_ecr_image: Checks if an image with a specific tag exists in ECR.
#     - select_target: Prompts the user to select a target for deployment or destruction.
#     - select_image_tag_from_list: Prompts the user to select an image tag from a list.
#     - initialize_terraform: Initializes Terraform with the appropriate backend configuration.
#     - disable_lb_deletion_protection: Disables deletion protection for a load balancer.
#     - check_for_ecr_repo: Checks if an ECR repository exists.
#     - check_asg_exists: Checks if an Auto Scaling Group exists.
#     - delete_asg: Deletes the Auto Scaling Group, this is to expediate the destruction of ecs cluster.
#     - authenticate_ecr: Authenticates to ECR.
#     - build_image: Builds a Docker image.
#     - fallback_build: Fallback function for building a Docker image as sometimes buildx fails on linux based system.
#     - push_image_to_ecr: Pushes a Docker image to ECR.
#     - build_and_push_image_to_ecr: Builds and pushes a Docker image to ECR.
#     - handle_ecr_repository: Handles ECR repository existence check and creation.
#     - select_or_create_image_tag: Selects or creates an image tag.
#     - deploy_ecs_cluster: Deploys an ECS cluster.
#     - destroy_ecs_cluster: Destroys an ECS cluster.
#     - deploy_ecr: Deploys an ECR repository.
#     - destroy_ecr: Destroys an ECR repository.
#     - deploy_https_listener: Deploys an HTTPS listener.
#     - destroy_https_listener: Destroys an HTTPS listener.
#     - main: (Entry Point)Main function that orchestrates the script's operations based on user input.


# Color codes
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'
REPO_URL="https://github.com/orgname-AI/appname-backend.git"
REPO_NAME="appname-backend"
REPO_OWNER="orgname-AI"
ENVIRONMENT=""
AWS_PROFILE=""
ECR_REPO_NAME=""
ASG_NAME=""
AWS_REGION="us-east-1"
SELECTED_IMAGE_TAG=""

check_github_token_access() {
    local github_token="${GITHUB_TOKEN}"

    # Function to verify token access to the repo
    verify_token_access() {
        local token="$1"
        curl -s -o /dev/null -w "%{http_code}" \
            -H "Authorization: token $token" \
            "https://api.github.com/repos/${REPO_OWNER}/${REPO_NAME}"
    }

    # Check if the token is set
    if [[ -z "$github_token" ]]; then
        echo "No GitHub token found in the environment. Please provide one."
    else
        # Verify the current token's access
        local status_code
        status_code=$(verify_token_access "$github_token")

        if [[ "$status_code" == "200" ]]; then
            echo "Current GitHub token has access to the repository '${REPO_OWNER}/${REPO_NAME}'." >&2 
            return 0
        else
            echo "Current GitHub token does not have access to the repository '${REPO_OWNER}/${REPO_NAME}'." >&2
        fi
    fi

    # Prompt the user for a new token
    while true; do
        read -rp "Enter a valid GitHub token: " github_token
        local status_code
        status_code=$(verify_token_access "$github_token")

        if [[ "$status_code" == "200" ]]; then
            echo "GitHub token successfully verified for repository '${REPO_OWNER}/${REPO_NAME}'." >&2
            export GITHUB_TOKEN="$github_token" # Update the environment variable
            return 0
        else
            echo "The provided token does not have access to the repository. Please try again." >&2
        fi
    done
}

prompt_choice() {
    local prompt="$1"
    shift
    local options=("$@") # All remaining arguments are options
    local choice
    while true; do
        echo -e "${YELLOW} $prompt" ${NC} >&2
        for i in "${!options[@]}"; do
            echo "$((i + 1)). ${options[$i]}" >&2 # Display option number and text
        done
        read -rp "Choose an option: " choice
        choice=$(echo "$choice" | tr -d '[:space:]') # Remove any leading/trailing spaces from choice
        if [[ "$choice" -ge 1 && "$choice" -le "${#options[@]}" ]]; then
            echo $((choice - 1)) # Output the index of the selected option (0-based)
            return 0             # Exit function with a success code
        else
            echo "Invalid choice. Please choose between 1 and ${#options[@]}." >&2
        fi
    done
}

usage() {
    cat <<EOF
Usage: $0 [options]

Options:
  -e, --environment       Select the environment (dev, prod, uat, custom)
  -o, --operation         Select operation (deploy, destroy)
  -t, --target            Select target (ecr, ecs_cluster, alb_https_listener, github_oidc, aws_chatbot, amp, chat, websocket, orgname_platform, embedding, monitoring, kinesis_consumer)
  -it, --image-tag        Specify the image tag (used for ECS deployment)
  -ci, --auto-approve      To Approve all confirmation
  -p, --plan              To Show the plan before applying changes

EOF
}

# Enhanced color codes and logging
log() {
    local level=$1
    local message=$2
    local color=""

    case "$level" in
    INFO) color='\033[0;32m' ;;  # Green
    WARN) color='\033[1;33m' ;;  # Yellow
    ERROR) color='\033[0;31m' ;; # Red
    DEBUG) color='\033[0;34m' ;; # Blue
    *) color='\033[0m' ;;        # Default/Reset
    esac

    printf "%b[%s]%b %s %s\n" "$color" "$level" "\033[0m" "$(date '+%Y-%m-%d %H:%M:%S') -" "$message" >&2
}

capitalize() {
    local string="$1"
    # Simple cross-platform capitalization
    if [[ -n "$string" ]]; then
        # Get first character and capitalize it, then append the rest
        local first_char=$(echo "$string" | cut -c1 | tr '[:lower:]' '[:upper:]')
        local rest_chars=$(echo "$string" | cut -c2-)
        echo "${first_char}${rest_chars}"
    else
        echo "$string"
    fi
}

error_exit() {
    log "ERROR" "$1"
    exit 1
}

get_ecr_repo_name() {
    echo "appname-server-$ENVIRONMENT"
}

check_for_requirements() {
    log "INFO" "Checking required dependencies for this script"
    # Check for required tools
    for tool in git aws; do
        if ! command -v $tool &>/dev/null; then
            error_exit "$tool is not installed or not in PATH."
        fi
    done

}
get_branch_name() {
    local branch_name
    case "$ENVIRONMENT" in
    prod)
        branch_name="main"
        ;;

    dev)
        branch_name="dev"
        ;;

    uat)
        branch_name="uat"
        ;;

    *)
        # ask for branch name
        read -rp "Enter the branch name: " branch_name
        ;;
    esac
    log "INFO" "Target branch name: $branch_name"
    echo "$branch_name"
}

# Retry function with exponential backoff
retry() {
    local max_attempts="${MAX_ATTEMPTS:-3}"
    local attempt=0
    local delay=1

    while [ "$attempt" -lt "$max_attempts" ]; do
        if "$@"; then return 0; fi

        attempt=$((attempt + 1))
        log "WARN" "Attempt $attempt of $max_attempts failed."
        sleep "$delay"
        delay=$((delay * 2 + RANDOM % 5))
    done

    log "ERROR" "Command failed after $max_attempts attempts: $*"
    return 1
}

# Interactive environment selection with custom option
select_environment() {
    local predefined_envs=("dev" "prod" "uat")
    local environments=("${predefined_envs[@]}" "custom")
    local selected_env

    # Check if an argument was passed
    if [[ -n "$1" ]]; then
        selected_env="$1"
        echo "$selected_env"
        return 0
    fi

    printf "${YELLOW}Select an environment by entering 1,2, 3:${NC}\n" >&2

    select choice in "${environments[@]}"; do
        case "$choice" in
        custom)
            read -rp "Enter custom environment name: " custom_env
            if [[ -n "$custom_env" ]]; then
                selected_env="$custom_env"
                break
            else
                log "ERROR" "Custom environment cannot be empty."
                continue
            fi
            ;;
        *)
            # TODO: Add validation for predefined environments
            selected_env="$choice"
            break
            ;;
        esac
    done

    echo "$selected_env"
}

# Determine AWS profile based on environment
get_aws_profile() {

    if [[ "$ENVIRONMENT" == "prod" ]]; then
        export AWS_PROFILE="appname-prod"
        echo "appname-prod"
    else
        echo "appname-dev"
        export AWS_PROFILE="appname-dev"
    fi
}

# Function to check and establish AWS SSO session
ensure_aws_sso_session() {
    export AWS_PROFILE="$AWS_PROFILE"

    # Validate input
    if [[ -z "$AWS_PROFILE" ]]; then
        log "ERROR" "AWS profile name cannot be empty"
        return 1
    fi

    # Attempt to verify existing SSO session
    log "INFO" "Checking SSO session for profile $AWS_PROFILE"

    # Use retry function to attempt SSO session validation
    if retry aws sts get-caller-identity &>/dev/null; then
        log "INFO" "Active SSO session found for $AWS_PROFILE"
    else
        # If get-caller-identity fails, attempt SSO login
        log "WARN" "No active SSO session. Attempting login."
        
        # Use retry for SSO login
        retry aws sso login || {
            log "ERROR" "SSO login failed for $AWS_PROFILE"
            exit 1
        }
        
        # Verify session after login
        retry aws sts get-caller-identity &>/dev/null || {
            log "ERROR" "Session verification failed after login"
            exit 1
        }
        
        log "INFO" "SSO login successful and session verified for $AWS_PROFILE"
    fi
    
    # ssocred is a handy cli tool that will grab temporary AWS CLI login credentials from AWS SSO and put them in ~/.aws/credentials
    # Why though? Tools like terraform are currently unable to handle AWS auth via SSO and rely the access key and secret being in the credentials file.
    ssocred $AWS_PROFILE || {
        log "ERROR" "Failed to assume role for profile $AWS_PROFILE"
        exit 1
    }
    log "INFO" "Assumed role for profile $AWS_PROFILE"
    return 0
}

# Delete all images in ECR repository for a specific environment
delete_ecr_images() {
    local repo_name="$1"
    log "INFO" "Checking for images in ECR repository: $repo_name"
    
    # Get image IDs
    local image_ids=$(aws ecr list-images --repository-name "$repo_name" --query 'imageIds[*].[imageDigest]' --output text)
    image_count=$(echo "$image_ids" | wc -l)
    log "INFO" "Number of images Found: $image_count"
    log "WARN" "Image IDs to be deleted: $image_ids"

    # Check if any images exist
    if [[ -z "$image_ids" ]]; then
        log "INFO" "No images found in $repo_name"
        return 0
    fi

    # Construct the --image-ids parameter with quoted image digests
    local image_ids_param=()
    while IFS= read -r image_id; do
        image_ids_param+=("imageDigest=$image_id")
    done <<<"$image_ids"

    # Directly pass the combined image IDs to the batch-delete-image command
    if ! retry aws ecr batch-delete-image \
        --repository-name "$repo_name" \
        --image-ids "${image_ids_param[@]}" &>/dev/null; then
        log "ERROR" "Failed to delete images from repository: $repo_name"
        exit 1
    fi

    log "INFO" "All images deleted from $repo_name"
}

fetch_ecr_image_tags() {

    log "INFO" "Fetching image tags from ECR repository: $ECR_REPO_NAME $AWS_PROFILE."

    local tags=$(AWS_PROFILE=$AWS_PROFILE retry aws ecr describe-images \
        --repository-name "$ECR_REPO_NAME" \
        --query 'imageDetails[*].imageTags[0]' \
        --output text 2>/dev/null)

    if [[ $? -ne 0 ]]; then
        log "ERROR" "Failed to fetch image tags from ECR repository: $ECR_REPO_NAME. Please check your AWS credentials and permissions."
        return 1
    fi
    read -r -a tag_array <<<"$tags"
    log "INFO" "${tag_array[*]}"

    if [[ ${#tag_array[@]} -eq 0 ]]; then
        log "INFO" "No images found in ECR repository: $ECR_REPO_NAME."
        return 1
    fi

    echo "${tag_array[*]}"
}

# Validate ECR image
check_ecr_image() {
    local image_tag="$1"
    log "INFO" "Checking if image with tag '$image_tag' exists in repository '$ECR_REPO_NAME'."

    # Check if the image exists in ECR
    local image_details
    image_details=$(retry aws ecr describe-images \
        --repository-name "$ECR_REPO_NAME" \
        --image-ids "imageTag=$image_tag" \
        --query 'imageDetails[0]' \
        --output text 2>/dev/null) || {
        log "ERROR" "Failed to retrieve image with tag '$image_tag'. It may not exist."
        return 1
    }

    # Return success if image details are found
    if [[ "$image_details" != "None" ]]; then
        log "INFO" "Image with tag '$image_tag' exists in ECR."
        return 0
    else
        log "INFO" "Image with tag '$image_tag' does not exist in ECR."
        return 1
    fi
}

# Interactive target selection

select_target() {
    local operation=$1
    local targets=()

    if [[ -n "$2" ]]; then
        echo "$2"
        return 0
    fi

    if [[ "$operation" == "deploy" ]]; then
        targets=("ecr" "ecs_cluster" "alb_https_listener" "aws_chatbot" "amp" "chat" "websocket" "github_oidc" "orgname_platform" "embedding" "monitoring" "kinesis_consumer")
    else
        targets=("ecr" "ecs_cluster" "alb_https_listener" "aws_chatbot" "amp" "chat" "websocket" "github_oidc" "orgname_platform" "embedding" "monitoring" "kinesis_consumer")
    fi

            echo -e "${YELLOW}Select target to $(capitalize "$operation"):${NC}" >&2
    select target in "${targets[@]}"; do
        case $target in
        "ecr" | "ecs_cluster" | "alb_https_listener" | "aws_chatbot" | "amp" | "chat" | "websocket" | "github_oidc" | "orgname_platform" | "embedding" | "monitoring" | "kinesis_consumer")
            echo "$target"
            return 0
            ;;
        *)
            echo -e "${RED}Invalid selection. Please choose a valid target.${NC}" >&2
            ;;
        esac
    done
}

select_image_tag_from_list() {
    local image_tags=("$@")
    echo "Select an image tag: $image_tags" >&2
    image_tags_array=(${image_tags})
    # image_tags
    local index="$(prompt_choice "Available Options" "${image_tags_array[@]}")"
    log "INFO" "Choosen Tag: ${image_tags_array[index]} "
    echo "${image_tags_array[index]}"
}

# Initialize Terraform
initialize_terraform() {
    local backend_config
    if [ "$ENVIRONMENT" == "prod" ]; then
        backend_config="backend_config/prod.tfbackend"
    else
        backend_config="backend_config/non_prod.tfbackend"
    fi

    retry terraform init -upgrade -reconfigure -backend-config="$backend_config" || {
        log "ERROR" "Failed to initialize Terraform."
        exit 1
    }

}

# Disable load balancer deletion protection
disable_lb_deletion_protection() {
    local lb_name="appname-server-$ENVIRONMENT"

    # Extract the load balancer ARN dynamically
    local load_balancer_arn=$(aws elbv2 describe-load-balancers --names "$lb_name" --query "LoadBalancers[0].LoadBalancerArn" --output text) &>/dev/null

    # Check if the ARN was retrieved successfully
    if [[ "$load_balancer_arn" == "None" || -z "$load_balancer_arn" ]]; then
        log "INFO" "Unable to find any LB named $lb_name ..."
        return 1
    fi

    log "INFO" "Disabling load balancer deletion protection for $lb_name with ARN: $load_balancer_arn "

    # Retry command to disable deletion protection
    retry aws elbv2 modify-load-balancer-attributes \
        --load-balancer-arn "$load_balancer_arn" \
        --attributes Key=deletion_protection.enabled,Value=false \
        --region us-east-1 &>/dev/null
}

check_for_ecr_repo() {
    local ecr_repo_name="$1"

    # Log repository check
    log "INFO" "Checking if ECR repository $ecr_repo_name exists"

    # Check if the ECR repository exists
    if aws ecr describe-repositories --repository-names "$ecr_repo_name" &>/dev/null; then
        log "INFO" "ECR repository $ecr_repo_name found."
    else
        error_exit "No ECR repository found with the name $ecr_repo_name."
    fi
}


# Function to check if an Auto Scaling Group exists
check_asg_exists() {
    local asg_name="$1"

    # Ensure the ASG name is provided
    if [[ -z "$asg_name" ]]; then
        log "ERROR" "No Auto Scaling Group name provided to check."
        return 1
    fi

    # Use the --query parameter to check if the Auto Scaling Group exists
    result=$(aws autoscaling describe-auto-scaling-groups \
        --auto-scaling-group-names "$asg_name" \
        --query 'AutoScalingGroups[0].AutoScalingGroupName' \
        --output text)

    # Check if the result is empty, which means the ASG does not exist
    if [[ "$result" == "None" ]]; then
        return 1 # ASG does not exist
    fi

    return 0 # ASG exists
}

# Main function to delete the Auto Scaling Group
delete_asg() {
    local asg_name="$1"

    # Ensure the ASG name is provided
    if [[ -z "$asg_name" ]]; then
        log "ERROR" "No Auto Scaling Group name provided."
        exit 1
    fi

    log "INFO" "Preparing to delete Auto Scaling Group '$asg_name'..."

    # Check if the Auto Scaling Group exists
    if ! check_asg_exists "$asg_name"; then
        log "ERROR" "Auto Scaling Group '$asg_name' does not exist."
        return 0
    fi

    # Force delete the Auto Scaling Group with retry
    log "INFO" "Attempting to delete Auto Scaling Group '$asg_name'..."
    if ! retry "aws autoscaling delete-auto-scaling-group \
          --auto-scaling-group-name $asg_name \
          --force"; then
        log "ERROR" "Failed to delete Auto Scaling Group '$asg_name'."
        exit 1
    else
        log "INFO" "Successfully deleted Auto Scaling Group '$asg_name'."
        return 0
    fi
}

# Authenticate to ECR
authenticate_ecr() {
    local aws_region="$1"
    local aws_account_id="$2"

    log "INFO" "Attempting to authenticate with ECR"

    aws ecr get-login-password --region "$aws_region" |
        docker login --username AWS --password-stdin "${aws_account_id}.dkr.ecr.${aws_region}.amazonaws.com" ||
        error_exit "ECR authentication failed"

    log "INFO" "ECR authentication successful"
}

build_image() {
    local img_tag="${1:-latest}" # Default to 'latest' if no tag is provided
    log "WARN" "Using image $img_tag"
    branch=$(get_branch_name)
    log "INFO" "Will be building from branch $branch"

    # Check if the 'appname-backend' repo exists, otherwise clone it
        # Remove existing repo folder if it exists
    if [ -d "$REPO_NAME" ]; then
        log "INFO" "Found existing repo folder - removing for a clean clone"
        rm -rf "$REPO_NAME" || {
            log "ERROR" "Failed to remove existing repo directory"
            exit 1
        }
    fi
    log "INFO" "Cloning fresh copy of branch $branch"
    git clone -b "$branch" --single-branch "https://$GITHUB_TOKEN@github.com/$REPO_OWNER/$REPO_NAME.git" &>/dev/null  || {
        log "ERROR" "Failed to clone repository"
        exit 1
    }
    log "INFO" "Moving to $REPO_NAME directory."
    cd "$REPO_NAME" || {
        log "ERROR" "Failed to enter repo directory"
        exit 1
    }

    # Validate combined length of ECR_REPO_NAME and img_tag
    local full_image_uri="${ECR_REPO_NAME}:${img_tag}"
    if [[ ${#full_image_uri} -gt 255 ]]; then
        log "ERROR" "Image URI exceeds 255 characters: $full_image_uri"
        exit 1
    fi
    log "INFO" "Using image URI: $full_image_uri"

    # First attempt: Build using docker buildx if available
    if docker buildx version &>/dev/null; then
        log "INFO" "Using docker buildx for multi-platform builds"
        docker buildx build --platform linux/arm64 --no-cache \
            --load \
            --build-arg NODE_ENV="$environment" \
            --build-arg VERSION="$img_tag" \
            --build-arg GITHUB_TOKEN="$GITHUB_TOKEN" \
            --progress=plain \
            -t "$full_image_uri" . || {
            log "ERROR" "Buildx build failed, falling back to regular docker build"
            # Fall back to regular Docker build
            fallback_build
        }
    else
        log "INFO" "docker buildx not available, falling back to regular docker build"
        fallback_build
    fi
    cd ..
    log "INFO" "Build completed successfully"
}

# Fallback build function for regular docker build
fallback_build() {            
    # Check if Docker is available and build the image using standard Docker build
    if ! command -v docker &>/dev/null; then
        log "ERROR" "Docker is not installed or not available in the system path"
        exit 1
    fi

    log "INFO" "Building ARM64 image using regular docker build"
    
    # If docker buildx isn't available, check for QEMU support (for ARM64 builds)
    if ! docker run --rm --privileged multiarch/qemu-user-static --reset -p yes; then
        log "ERROR" "QEMU emulation failed. Cannot build ARM64 image on this system."
        exit 1
    fi

    docker build --platform linux/arm64 --no-cache \
        --load \
        --build-arg NODE_ENV="$environment" \
        --build-arg VERSION="$img_tag" \
        --build-arg GITHUB_TOKEN="$GITHUB_TOKEN" \
        --progress=plain \
        -t "$full_image_uri" . || {
        log "ERROR" "Docker build failed"
        exit 1
    }
}


push_image_to_ecr() {
    local img_tag="$1"

    # Ensure required variables are set
    if [[ -z "$img_tag" ]]; then
        error_exit "Image tag and Dockerfile must be provided"
    fi
    # Get AWS Account ID
    aws_account_id=$(aws sts get-caller-identity --query 'Account' --output text) || error_exit "Failed to get AWS account ID"
    log "INFO" "AWS Account ID: $aws_account_id"

    # Construct ECR image URI
    ecr_image="$aws_account_id.dkr.ecr.${AWS_REGION}.amazonaws.com/$ECR_REPO_NAME:$img_tag"

    # Validate the length of the ECR image URI
    if [[ ${#ecr_image} -gt 255 ]]; then
        error_exit "ECR image URI exceeds 255 characters: $ecr_image"
    fi
    log "INFO" "ECR Image URI: $ecr_image"

    # Tag the Docker image
    log "INFO" "Tagging image $ECR_REPO_NAME:$img_tag as $ecr_image"
    docker tag "$ECR_REPO_NAME:$img_tag" "$ecr_image" || error_exit "Docker tagging failed"

    # Authenticate to ECR
    log "INFO" "Authenticating to ECR in region $AWS_REGION"
    authenticate_ecr "$AWS_REGION" "$aws_account_id" || error_exit "Failed to authenticate with ECR"

    # Check if the ECR repository exists
    log "INFO" "Checking if ECR repository $ECR_REPO_NAME exists"
    check_for_ecr_repo "$ECR_REPO_NAME" || error_exit "ECR repository $ECR_REPO_NAME does not exist"

    # Push the image to ECR
    log "INFO" "Pushing image $ecr_image to ECR"
    docker push "$ecr_image" || error_exit "Docker push failed"

    # Cleanup local images
    log "INFO" "Cleaning up local Docker images"
    docker rmi "$ECR_REPO_NAME:$img_tag" "$ecr_image" &>/dev/null || log "WARN" "Failed to remove local Docker images"

    log "INFO" "Deployment completed successfully!"
}

build_and_push_image_to_ecr() {
    local image_tag="$1"
    check_github_token_access
    build_image "$image_tag"
    push_image_to_ecr "$image_tag"
}
# Function to handle ECR repository existence check and creation
handle_ecr_repository() {
    if ! aws ecr describe-repositories --repository-names "$ECR_REPO_NAME" >/dev/null 2>&1; then
        echo "ECR repository '$ECR_REPO_NAME' does not exist." >&2
        local options=("Create a new ECR repository: $ECR_REPO_NAME" "Exit")
        prompt_choice "Options:" "${options[@]}"
        local choice=$?
        if [[ "$choice" == "0" ]]; then
            if aws ecr create-repository --repository-name "$ECR_REPO_NAME" >/dev/null; then
                log "INFO" "Created a new ECR repository: $ECR_REPO_NAME"
            else
                log "ERROR" "Failed to create ECR repository: $ECR_REPO_NAME"
                exit 1
            fi
        else
            echo "Exiting." >&2
            exit 0
        fi
    fi
}

select_or_create_image_tag() {
    local default_tag="$1"
    # Check if the default tag exists
    if [[ -n "$default_tag" && $(check_ecr_image "$default_tag") == "true" ]]; then
        log "INFO" "Proceeding with img $default_tag"
        SELECTED_IMAGE_TAG="$default_tag"
        return 0 # Exit early if the default tag exists
    fi

    # Fetch existing image tags
    local image_tags=$(fetch_ecr_image_tags)

    if [[ -z "$image_tags" ]]; then
        echo "No images found in ECR. Creating a new image..." >&2
        local options=("Build a new image and push it to ECR" "Exit")
        local choice
        choice=$(prompt_choice "Choose an option:" "${options[@]}")

        if [[ "$choice" -eq 0 ]]; then
            read -rp "Enter an image tag for the new image: " tag
            SELECTED_IMAGE_TAG="$tag"
            build_and_push_image_to_ecr "$tag"
            return 0
        else
            log "WARN" "Exiting......."
            exit 1
        fi
    fi

    echo -e "${YELLOW}There are few images available in ECR...${NC}" >&2
    local options=("Create a new image and push to ECR" "Select one from existing")
    local choice
    choice=$(prompt_choice "Choose an option:" "${options[@]}")

    if [[ "$choice" -eq 0 ]]; then
        read -rp "Enter an image tag for the new image: " tag
        SELECTED_IMAGE_TAG="$tag"
        log "INFO" "Building with tag : $SELECTED_IMAGE_TAG"
        build_and_push_image_to_ecr "$tag" 
        return 0
    else
        # Prompt the user to select an image tag
        local tag="$(select_image_tag_from_list "${image_tags[@]}")"
        SELECTED_IMAGE_TAG="$tag"
        return 0
    fi

}

# Reusable function to handle plan/apply logic for all deployment targets
deploy_with_plan() {
    local target_name="$1"
    local terraform_target="$2"
    local terraform_vars=("${@:3}")  # Additional terraform variables
    
    # Add auto-approve flag if auto_approve is true
    local auto_approve_flag=""
    if [[ "$auto_approve" == true ]]; then
        auto_approve_flag="-auto-approve"
    fi

    if [[ "$plan" == true ]]; then
        echo -e "\n${BLUE}🔍 PLAN MODE: ${target_name} Deployment${NC}" >&2
        echo -e "${BLUE}Showing what would be deployed without making changes...${NC}\n" >&2
        
        log "INFO" "Running terraform plan for ${target_name}"
        terraform plan -target="$terraform_target" "${terraform_vars[@]}" || {
            log "ERROR" "Terraform plan failed."
            exit 1
        }
        log "INFO" "Terraform plan completed successfully."

        # exit if only plan is requested
        echo -e "\n${GREEN}✅ PLAN COMPLETED SUCCESSFULLY${NC}" >&2
        echo -e "${GREEN}No changes were made to your infrastructure.${NC}" >&2
        echo -e "${GREEN}To apply these changes, run the same command without the -p/--plan flag.${NC}\n" >&2
        log "INFO" "Exiting after plan as requested."
        exit 0
    fi
    
    # Execute terraform apply
    retry terraform apply -target="$terraform_target" "${terraform_vars[@]}" $auto_approve_flag || {
        log "ERROR" "${target_name} deployment failed."
        exit 1
    }
    
    log "INFO" "${target_name} deployment succeeded"
}

deploy_ecs_cluster() {
    local selected_tag="$1"
    local use_existing_image="$2"
    
    # Check if ECR repository exists
    handle_ecr_repository
    
    # Build terraform variable arguments
    local terraform_vars=()
    
    # If image tag is provided, use that instead of existing image
    if [[ -n "$selected_tag" ]]; then
        log "INFO" "Using specified image tag: $selected_tag"
        
        # Validate that the image exists in ECR
        log "INFO" "Validating image tag '$selected_tag' exists in ECR repository '$ECR_REPO_NAME'..."
        if ! check_ecr_image "$selected_tag"; then
            log "ERROR" "Image with tag '$selected_tag' does not exist in ECR repository '$ECR_REPO_NAME'."
            log "ERROR" "Please provide a valid image tag or use the -it flag without a value to select from available images."
            exit 1
        fi
        log "INFO" "Image validation successful. Proceeding with deployment."
        
        # Add all image tag variables at once
        terraform_vars=(
            "-var=chat_image_tag=$selected_tag"
            "-var=websocket_image_tag=$selected_tag"
            "-var=ecs_image_tag=$selected_tag"
        )
        log "INFO" "Selected image tag: $selected_tag"
    # If -it flag was provided without value, prompt for image selection
    elif [[ "$use_existing_image" == true ]]; then
        log "INFO" "Image tag flag provided without value, prompting for selection"
        select_or_create_image_tag "" || return 1
        selected_tag="$SELECTED_IMAGE_TAG"
        # Add all image tag variables at once
        terraform_vars=(
            "-var=chat_image_tag=$selected_tag"
            "-var=websocket_image_tag=$selected_tag"
            "-var=ecs_image_tag=$selected_tag"
        )
        log "INFO" "Selected image tag: $selected_tag"
    # Otherwise try to use existing deployed image (Terraform will fetch from running service)
    # Note: This will fail for initial deployments - use -it flag for first deployment
    else
        log "INFO" "No image tag specified, will use current deployed image (if service exists)"
        log "INFO" "If this is an initial deployment, use -it flag to select/create an image"
        terraform_vars=()
    fi
        
    # Run terraform refresh first
    terraform refresh

    # Use the reusable deploy function with terraform variables
    deploy_with_plan "ECS Cluster" "module.ecs_cluster" "${terraform_vars[@]}"
}


destroy_ecs_cluster() {
    disable_lb_deletion_protection
    delete_asg "$ASG_NAME"
    retry terraform destroy -target="module.ecs_cluster"
}

deploy_ecr() {
    deploy_with_plan "ECR Repository" "module.ecr"
}

destroy_ecr() {
    # Delete all images in ecr
    log "WARN" "Deleting all images in $ECR_REPO_NAME"
    delete_ecr_images "$ECR_REPO_NAME"
    # Destroy ecr
    log "WARN" "Destroying ecr"
    retry terraform destroy -target="module.ecr" -auto-approve
}

deploy_https_listener() {
    deploy_with_plan "HTTPS Listener" "module.alb_https_listener"
}

destroy_https_listener() {
    retry terraform destroy -target="module.alb_https_listener" -auto-approve
}

deploy_aws_chatbot() {
    deploy_with_plan "AWS Chatbot" "module.aws_chatbot"
}

destroy_aws_chatbot() {
    retry terraform destroy -target="module.aws_chatbot" -auto-approve
}

deploy_github_oidc() {
    deploy_with_plan "GitHub OIDC" "module.github_oidc"
}

destroy_github_oidc() {
    retry terraform destroy -target="module.github_oidc" -auto-approve
}

deploy_amp() {
    # Check if environment is production
    if [[ "$ENVIRONMENT" != "prod" ]]; then
        log "WARN" "Amazon Managed Prometheus (AMP) only deploys in production environment"
        log "INFO" "Current environment is '$ENVIRONMENT'. AMP deployment skipped."
        exit 0
    fi
    deploy_with_plan "Amazon Managed Prometheus (AMP)" "module.amp[0]"
}

destroy_amp() {
    # Check if environment is production
    if [[ "$ENVIRONMENT" != "prod" ]]; then
        log "WARN" "Amazon Managed Prometheus (AMP) only exists in production environment"
        log "INFO" "Current environment is '$ENVIRONMENT'. Nothing to destroy."
        exit 0
    fi
    retry terraform destroy -target="module.amp[0]" -auto-approve
}

# Generic deployment function for microservices
deploy_microservice() {
    local service_name="$1"
    local image_tag_var="$2"
    local selected_tag="$3"
    local use_existing_image="$4"
    
    # Check if ECR repository exists
    handle_ecr_repository
    
    # Build terraform variable arguments
    local terraform_vars=()
    
    # If image tag is provided, use that instead of existing image
    if [[ -n "$selected_tag" ]]; then
        log "INFO" "Using specified image tag: $selected_tag"
        terraform_vars=(
            "-var=${image_tag_var}=$selected_tag"
        )
        log "INFO" "Selected image tag: $selected_tag"
    # If -it flag was provided without value, prompt for image selection
    elif [[ "$use_existing_image" == true ]]; then
        log "INFO" "Image tag flag provided without value, prompting for selection"
        select_or_create_image_tag "" || return 1
        selected_tag="$SELECTED_IMAGE_TAG"
        terraform_vars=(
            "-var=${image_tag_var}=$selected_tag"
        )
        log "INFO" "Selected image tag: $selected_tag"
    # Otherwise try to use existing deployed image (Terraform will fetch from running service)
    # Note: This will fail for initial deployments - use -it flag for first deployment
    else
        log "INFO" "No image tag specified, will use current deployed image (if service exists)"
        log "INFO" "If this is an initial deployment, use -it flag to select/create an image"
        terraform_vars=()
    fi
        
    # Run terraform refresh first (with variables to prevent data source errors)
    terraform refresh "${terraform_vars[@]}"

    # Add auto-approve flag if auto_approve is true
    local auto_approve_flag=""
    if [[ "$auto_approve" == true ]]; then
        auto_approve_flag="-auto-approve"
    fi

    if [[ "$plan" == true ]]; then
        log "INFO" "Running terraform plan"
        terraform plan -target="module.microservices[\"${service_name}\"]" "${terraform_vars[@]}" || {
            log "ERROR" "Terraform plan failed."
            exit 1
        }
        log "INFO" "Terraform plan completed successfully."

        # exit if only plan is requested
        log "INFO" "Exiting after plan as requested."
        exit 0
    fi
    
    # Execute terraform apply with the constructed variables
    retry terraform apply -target="module.microservices[\"${service_name}\"]" "${terraform_vars[@]}" $auto_approve_flag || {
        log "ERROR" "Deployment to ECS failed."
        exit 1
    }
    
    log "INFO" "Deployment to ECS succeeded"
}

# Generic destroy function for microservices
destroy_microservice() {
    local service_name="$1"
    local image_tag_var="$2"
    
    # Use a dummy image tag to prevent terraform from trying to fetch current service
    # This avoids the "no matching ECS Service found" error during destroy operations
    retry terraform destroy -target="module.microservices[\"${service_name}\"]" -var="${image_tag_var}=dummy-tag-for-destroy"
}

deploy_chat() {
    deploy_microservice "chat" "chat_image_tag" "$1" "$2"
}

destroy_chat() {
    destroy_microservice "chat" "chat_image_tag"
}

deploy_websocket() {
    deploy_microservice "websocket" "websocket_image_tag" "$1" "$2"
}

destroy_websocket() {
    destroy_microservice "websocket" "websocket_image_tag"
}

deploy_orgname_platform() {
    deploy_microservice "orgname_platform" "orgname_platform_image_tag" "$1" "$2"
}

destroy_orgname_platform() {
    destroy_microservice "orgname_platform" "orgname_platform_image_tag"
}

deploy_embedding() {
    deploy_microservice "embedding" "embedding_image_tag" "$1" "$2"
}

destroy_embedding() {
    destroy_microservice "embedding" "embedding_image_tag"
}

deploy_monitoring() {
    # Monitoring services are production-only
    if [[ "$ENVIRONMENT" != "prod" ]]; then
        log "ERROR" "Monitoring services can only be deployed to production environment"
        log "INFO" "Current environment is '$ENVIRONMENT'."
        log "INFO" "To deploy monitoring, use: ./manage_infra.sh -e prod -o deploy -t monitoring -ci"
        exit 1
    fi
    
    # Check if AMP workspace exists
    log "INFO" "Verifying Amazon Managed Prometheus (AMP) workspace exists..."
    local amp_exists=$(terraform state list 2>/dev/null | grep -c "module.amp\[0\]" || echo "0")
    if [[ "$amp_exists" == "0" ]]; then
        log "ERROR" "Amazon Managed Prometheus (AMP) must be deployed first"
        log "INFO" "Deploy AMP with: ./manage_infra.sh -e prod -o deploy -t amp -ci"
        exit 1
    fi
    
    log "INFO" "AMP workspace verified"
    
    # Check if monitoring_config.yaml exists
    if [[ ! -f "monitoring_config.yaml" ]]; then
        log "ERROR" "monitoring_config.yaml not found"
        log "INFO" "Please configure monitoring_config.yaml with monitoring targets"
        exit 1
    fi
    
    log "INFO" "Deploying monitoring services from monitoring_config.yaml"
    
    # Monitoring service (currently: Typesense)
    deploy_with_plan "Monitoring Services" "module.monitoring[0]"
    
}

destroy_monitoring() {
    # Monitoring services are production-only
    if [[ "$ENVIRONMENT" != "prod" ]]; then
        log "ERROR" "Monitoring services only exist in production environment"
        log "INFO" "Current environment is '$ENVIRONMENT'. Nothing to destroy."
        exit 1
    fi
    
    log "INFO" "Destroying monitoring services"
    
    # Destroy monitoring service
    retry terraform destroy -target="module.monitoring[0]" -auto-approve
    
    # Future: Add other monitoring targets here
    # retry terraform destroy -target="module.monitoring_redis[0]" -auto-approve
}

deploy_kinesis_consumer() {
    deploy_microservice "kinesis_consumer" "kinesis_consumer_image_tag" "$1" "$2"
}

destroy_kinesis_consumer() {
    destroy_microservice "kinesis_consumer" "kinesis_consumer_image_tag"
}

# Main deployment function
main() {

    local target="" operation image_tag="" auto_approve=false ecr_repo_name environment aws_profile="" use_existing_image=false plan=false
    usage
    check_for_requirements
    #Handle arguments
    while [[ $# -gt 0 ]]; do
        case "$1" in
        -ci | --auto-approve)
            auto_approve=true
            shift 1
            ;;
        -e | --environment)
            environment="$2"
            shift 2
            ;;
        -o | --operation)
            operation="$2"
            shift 2
            ;;
        -t | --target)
            target="$2"
            shift 2
            ;;
        -it | --image-tag)
            if [[ -n "$2" && ! "$2" =~ ^- ]]; then
                image_tag="$2"
                use_existing_image=true
                shift 2
            else
                # -it flag with no value, will prompt user
                use_existing_image=true
                shift 1
            fi
            ;;
        -p | --plan)
            plan=true
            shift 1
            ;;
        *)
            echo "Unknown argument: $1" >&2
            exit 1
            ;;
        esac
    done

    # Environment selection (if not passed)
    ENVIRONMENT=$(select_environment "$environment")
    log "INFO" "Selected environment: $ENVIRONMENT"
    ECR_REPO_NAME="appname-server-$ENVIRONMENT"
    ASG_NAME="appname-server-$ENVIRONMENT"
    # AWS profile
    AWS_PROFILE=$(get_aws_profile)
    log "INFO" "Using AWS Profile: $AWS_PROFILE"
    ensure_aws_sso_session
    # Operation selection (if not passed)
    # TODO: add validation
    if [[ -z "$operation" ]]; then
        local operations=("deploy" "destroy")
        echo -e "${YELLOW}Select operation:${NC}" >&2
        select operation in "${operations[@]}"; do
            [[ -n "$operation" ]] && break
        done
    fi
    log "INFO" "Selected operation: $operation"

    # Target selection (if not passed)
    target=$(select_target "$operation" "$target")
    log "INFO" "Selected target: $target"

    # Log selected configuration
    echo -e "${GREEN}Configuration:${NC}" >&2
    echo -e "${GREEN}Environment: $ENVIRONMENT${NC}" >&2
    echo -e "${GREEN}Operation: $(capitalize "$operation")${NC}" >&2
    echo -e "${GREEN}Target: $target${NC}" >&2
    
    # Show plan mode warning if plan flag is set
    if [[ "$plan" == true ]]; then
        echo -e "\n${YELLOW}⚠️  PLAN MODE ENABLED ⚠️${NC}" >&2
        echo -e "${YELLOW}This execution will ONLY show the Terraform plan.${NC}" >&2
        echo -e "${YELLOW}To apply changes, run without the -p/--plan flag.${NC}\n" >&2
    fi

    if [[ "$auto_approve" == false ]]; then
        read -rp "Proceed with ${operation}? (y/N): " confirm
        [[ ! "$confirm" =~ ^[Yy]$ ]] && {
            echo "Operation cancelled." >&2
            exit 1
        }
    fi
    # Perform the selected operation (placeholder)
    log "INFO" "Running operation $operation on target $target"

    # Initialize Terraform
    initialize_terraform

    # Select Terraform workspace
    retry terraform workspace select -or-create "$ENVIRONMENT"

    # Deployment/Destroy logic
    case $operation in
    deploy)
        case $target in
        ecr)
            deploy_ecr
            ;;
        ecs_cluster)
            deploy_ecs_cluster "$image_tag" "$use_existing_image"
            ;;
        alb_https_listener)
            deploy_https_listener
            ;;
        aws_chatbot)
            deploy_aws_chatbot
            ;;
        amp)
            deploy_amp
            ;;
        github_oidc)
            deploy_github_oidc
            ;;
        chat)
            deploy_chat "$image_tag" "$use_existing_image"
            ;;
        websocket)
            deploy_websocket "$image_tag" "$use_existing_image"
            ;;
        orgname_platform)
            deploy_orgname_platform "$image_tag" "$use_existing_image"
            ;;
        embedding)
            deploy_embedding "$image_tag" "$use_existing_image"
            ;;
        monitoring)
            deploy_monitoring
            ;;
        kinesis_consumer)
            deploy_kinesis_consumer "$image_tag" "$use_existing_image"
            ;;
        esac
        ;;
    destroy)
        case $target in
        ecr)
            destroy_ecr
            ;;
        ecs_cluster)
            destroy_ecs_cluster
            ;;
        alb_https_listener)
            destroy_https_listener
            ;;
        aws_chatbot)
            destroy_aws_chatbot
            ;;
        amp)
            destroy_amp
            ;;
        github_oidc)
            destroy_github_oidc
            ;;
        chat)
            destroy_chat
            ;;
        websocket)
            destroy_websocket
            ;;
        orgname_platform)
            destroy_orgname_platform "$image_tag" "$use_existing_image"
            ;;
        embedding)
            destroy_embedding
            ;;
        monitoring)
            destroy_monitoring
            ;;
        kinesis_consumer)
            destroy_kinesis_consumer
            ;;
        esac
        ;;
    esac

    echo -e "${GREEN}Operation completed successfully!${NC}" >&2
}

main "$@"