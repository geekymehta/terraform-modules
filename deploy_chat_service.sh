#!/bin/bash
#===============================================================================
# Script: deploy_chat_service.sh
# 
# Description: Automated deployment and management for orgname chat services.
# High level overview:
# - Deployment of New ECS services (chat & WebSocket)
# - This script does not route traffic to new services or cutover traffic from existing one
# - Routing traffic to both chat and websocket service will be handled outside of this script through growthbook
# - Once all the traffic has been cutover to new ECS services, the old websocket service will be removed
# 
# Details:
# - This script is divided into 3 phases:
# Phase 1: New Service Deployment
#          Deployment of new ECS services for chat and websocket with certificate validation while keeping the old websocket service running in parallel
#          Update ALB HTTPS configuration to add path based routing for new services
# Phase 2: Detaches old ws service and waits for the connection to drain from old websocket service and cleans up legacy resources and configuration of HTTP->HTTPS redirection
# 
# Prerequisites:
# - AWS CLI, Terraform, Git, curl installed
# - Cloudflare DNS access for certificate validation
# - AWS credentials configured
#
# Usage:
# Interactive mode: ./deploy_chat_service.sh [environment]
# CI/CD mode:       ./deploy_chat_service.sh --ci [environment] [--confirm-all]
#
# Examples:
#   Deploy to dev with prompts:   ./deploy_chat_service.sh dev
#   Full CI/CD deployment:        ./deploy_chat_service.sh --ci prod --confirm-all
#===============================================================================

# Color codes for better readability
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
DEFAULT_ENV="dev"
VALID_ENVS=("dev" "uat" "prod")
CI_MODE=false
CONFIRM_ALL=false

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        --ci)
            CI_MODE=true
            shift
            ;;
        --confirm-all)
            CONFIRM_ALL=true
            shift
            ;;
        *)
            ENVIRONMENT=${1:-$DEFAULT_ENV}
            shift
            ;;
    esac
done

ENVIRONMENT=${ENVIRONMENT:-$DEFAULT_ENV}

# Log function with timestamp and color coding
log() {
    local level=$1
    local message=$2
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    local color=""
    
    case "$level" in
        INFO) color=$GREEN ;;
        WARN) color=$YELLOW ;;
        ERROR) color=$RED ;;
        STEP) color=$BLUE ;;
        SUCCESS) color=$GREEN ;;
        *) color=$NC ;;
    esac
    
    echo -e "${color}[${level}]${NC} ${timestamp} - ${message}"
}

# Retry function with exponential backoff
retry() {
    local max_attempts="${MAX_ATTEMPTS:-3}"
    local attempt=0
    local delay=1

    while [ "$attempt" -lt "$max_attempts" ]; do
        if eval "$*"; then return 0; fi

        attempt=$((attempt + 1))
        log "WARN" "Attempt $attempt of $max_attempts failed."
        sleep "$delay"
        delay=$((delay * 2 + RANDOM % 5))
    done

    log "ERROR" "Command failed after $max_attempts attempts: $*"
    return 1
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

# CI/CD confirmation handler
ci_confirm() {
    local message=$1
    local default=${2:-Y}
    
    if $CONFIRM_ALL; then
        log "INFO" "Auto-confirming: ${message}"
        return 0
    fi
    
    if $CI_MODE; then
        log "INFO" "CI Mode - auto-confirming with default: ${default}"
        [[ $default == "Y" ]]
    else
        confirm "$message" "$default"
    fi
}

# Interactive confirmation handler
confirm() {
    local message=$1
    local default=${2:-N}
    
    if $CI_MODE; then
        log "INFO" "CI Mode - skipping prompt: ${message}"
        return 0
    fi

    local prompt
    [[ $default == "Y" ]] && prompt="[Y/n]" || prompt="[y/N]"
    
    while true; do
        read -p "$(echo -e "${BLUE}[CONFIRM]${NC} ${message} ${prompt}: ")" response
        case "${response:-$default}" in
            [Yy]* ) return 0 ;;
            [Nn]* ) return 1 ;;
            * ) echo "Please answer yes or no." ;;
        esac
    done
}

# Validate environment and tools
validate_prerequisites() {
    log "STEP" "Validating deployment prerequisites"
    
    # Check required tools
    local tools=("git" "terraform" "curl" "aws")
    for tool in "${tools[@]}"; do
        if ! command -v $tool &> /dev/null; then
            log "ERROR" "Required tool missing: $tool"
            exit 1
        fi
    done

    # Validate environment
    if ! [[ " ${VALID_ENVS[*]} " =~ " ${ENVIRONMENT} " ]]; then
        log "ERROR" "Invalid environment: $ENVIRONMENT. Valid options: ${VALID_ENVS[*]}"
        exit 1
    fi

    # Check infrastructure script
    if [[ ! -x "./manage_infra.sh" ]]; then
        log "ERROR" "Missing executable manage_infra.sh in current directory"
        exit 1
    fi
}

# To verify that the acm certificate have been issued/validated 
# before we start routing traffic to the new websocket service 
check_cert_status_verification() {
    log "INFO" "Checking certificate validation status"

    local primary_domain="${ENVIRONMENT}.api.com"
    local cert_arns
    local searched_certs=""

    log "INFO" "Primary domain: $primary_domain"

    # Fetch all certificate ARNs for the primary domain
    cert_arns=$(aws acm list-certificates \
        --query "CertificateSummaryList[?DomainName=='${primary_domain}'].CertificateArn" \
        --output text)

    if [ -z "$cert_arns" ]; then
        log "ERROR" "No certificate found for: $primary_domain"
        return 1
    fi

    for cert_arn in $cert_arns; do
        searched_certs="$searched_certs $cert_arn"

        if [ "$(aws acm describe-certificate \
            --certificate-arn "$cert_arn" \
            --query "Certificate.Status" \
            --output text)" == "ISSUED" ]; then
            log "SUCCESS" "Found the required certificate and the status is ISSUED: $cert_arn"
            return 0
        fi
    done

    log "ERROR" "No certificate found with Subdomain: $primary_domain"
    log "ERROR" "Checked certificates:$searched_certs"
    return 1
}

checkout_branch() {
    local branch=$1
    git fetch origin $branch:$branch || {
        log "ERROR" "Failed to fetch $branch branch"
        exit 1
    }
    git checkout $branch || {
        log "ERROR" "Failed to checkout to $branch branch"
        exit 1
    }
    git pull origin $branch || {
        log "ERROR" "Failed to pull changes from $branch branch"
        exit 1
    }
}

# Phase 1: - initial deployment and validation
#          - Verify certificate validation and update ALB HTTPS configuration
deploy_new_service() {
    log "STEP" "Phase 1: New Service Deployment"
    log "INFO" "This phase handles:"
    log "INFO" "- Deployment of new ECS services (chat & WebSocket)"
    log "INFO" "- Certificate validation for new services"
    log "INFO" "- Update ALB HTTPS configuration to add path based routing for new services"
    log "INFO" "- This phase does not route traffic to new ECS services or cutover traffic from existing chat handler or old websocket service"
    if ci_confirm "Proceed with deployment of new websocket and chat service?" "Y"; then
        # Deploy core infrastructure

        ./manage_infra.sh -e "${ENVIRONMENT}" -o deploy -t ecs_cluster -it -ci -p || {
            log "ERROR" "Core infrastructure deployment failed"
            exit 1
        }

        log "SUCCESS" "ECS services deployed successfully"
    else
        log "WARN" "Deployment canceled by user"
        return 1
    fi

    update_alb_config || {
        log "ERROR" "Failed updating ALB configuration"
        log "ERROR" "Please resolve certificate validation issues before proceeding and re-run the script"
        exit 1
    }
}

health_check(){
    chat_health_check_url="http://$ENVIRONMENT.api.com/chat/health"
    ws_health_check_url="http://$ENVIRONMENT.api.com/ws/health"
    old_ws_health_check_url=""
    if [[ "$ENVIRONMENT" == "prod" ]]; then
        old_ws_health_check_url="http://ws.api.com/health"
    else
        old_ws_health_check_url="http://$ENVIRONMENT.api.com/health"
    fi

    log "INFO" "Performing health check for old websocket service at $old_ws_health_check_url"
    if curl -s --head "$old_ws_health_check_url" | grep "200 OK" > /dev/null; then
        log "SUCCESS" "Old Websocket service is healthy"
    else
        log "ERROR" "Old Websocket service health check failed"
        return 1
    fi

    log "INFO" "Performing health check for chat service at $chat_health_check_url"
    if curl -s --head "$chat_health_check_url" | grep "200 OK" > /dev/null; then
        log "SUCCESS" "Chat service is healthy"
    else
        log "ERROR" "Chat service health check failed"
        return 1
    fi

    log "INFO" "Performing health check for websocket service at $ws_health_check_url"
    if curl -s --head "$ws_health_check_url" | grep "200 OK" > /dev/null; then
        log "SUCCESS" "New Websocket service is healthy"
    else
        log "ERROR" "New Websocket service health check failed"
        return 1
    fi
}

update_alb_config(){
    # Validate deployment
    log "INFO" "ALB Configuration Update"
    log "INFO" "1. Verify Certificate validation status"
    log "INFO" "2. Update ALB HTTPS configuration to add path based routing for new services"

    health_check || {
        log "ERROR" "Please resolve health check issues before proceeding and re-run the script"
        exit 1
    }

    get_aws_profile
    ensure_aws_sso_session
    check_cert_status_verification || exit 1

    # Configure HTTPS routing
    log "INFO" "Updating ALB HTTPS Listener configuration..."
    ./manage_infra.sh -e "${ENVIRONMENT}" -o deploy -t alb_https_listener -ci || {
        log "ERROR" "ALB configuration failed"
        log "ERROR" "Please resolve certificate validation issues before proceeding and re-run the script"
        log "ERROR" "Exiting..."
        exit 1
    }
    log "SUCCESS" "Traffic routing configured successfully"
    return 0
}

# Phase 2: Cleanup of legacy resources
legacy_resources_cleanup() {
    if $CI_MODE; then
        log "WARN" "Phase 2: Legacy Resource Cleanup is disabled in CI mode. Skipping."
        return 0
    fi
    log "STEP" "Phase 2: Legacy Resource Cleanup"
    log "INFO" "This phase handles:"
    log "INFO" "- Detach old websocket ECS Service from ALB"
    log "INFO" "- Add HTTP->HTTPS redirection configuration"
    log "INFO" "- Destroy old ECS service and its related resources"
    log "WARN" "This phase should only be run after all traffic has been cutover to new ECS services"

    if ci_confirm "Perform final cleanup?" "Y"; then
        # HTTP redirection is now always enabled by default
        log "INFO" "HTTP->HTTPS redirection is now always enabled"

        # Granular Resource Cleanup
        local cleanup_branches=(
            "remove-old-ecs-service"
            "cleanup-unused-resource"
        )
        
        for branch in "${cleanup_branches[@]}"; do
            log "INFO" "Executing cleanup from ${branch}"
            checkout_branch "$branch"
            ./manage_infra.sh -e "${ENVIRONMENT}" -o deploy -t ecs_cluster -ci || {
                log "ERROR" "Cleanup failed for ${branch}"
                exit 1
            }
        done

        log "SUCCESS" "Finalization completed for ${ENVIRONMENT} environment"
        return 0
    else
        log "WARN" "Finalization canceled by user"
        return 1
    fi
}

# Main execution flow
main() {
    echo -e "${GREEN}"
    echo "==========================================================="
    echo "  orgname Chat Service Deployment Pipeline (${ENVIRONMENT})  "
    echo "==========================================================="
    
    # Replace the comment block with the following logs:
    echo "High Level Overview of the script:"
    echo " - Deployment of New ECS services (chat & WebSocket)"
    echo " - Route traffic to new websocket services and cutover traffic from old websocket service"
    echo " - This script does not route traffic to new ECS services or cutover traffic from existing chat handler or old websocket service"
    echo " - Routing traffic to new ECS services will be handled outside of this script through growthbook"
    echo " - Once all the traffic has been cutover to new ECS services, the old websocket service will be removed"

    echo "Details:"
    echo " - This script is divided into 3 phases:"
    echo "   Phase 1: Deployment of new ECS services with certificate validation and keeping the old websocket service running in parallel"
    echo "   Phase 2: To Cleanup of legacy resources and configuration of HTTP->HTTPS redirection. To be run only aftera ll the traffic has been cutover to new ECS services"
    echo "==========================================================="
    
    echo -e "${NC}"

    validate_prerequisites

    deploy_new_service || {
        log "ERROR" "Deployment failed. Please check the logs for details."
        exit 1
    }
    legacy_resources_cleanup || {
        log "ERROR" "Something went wrong during the cleanup phase, exiting..."
        exit 1
    }

    log "INFO" "Deployment process completed for ${ENVIRONMENT} environment"
}

# Execute main function
main