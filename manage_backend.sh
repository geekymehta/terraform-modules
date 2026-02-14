#!/bin/bash

# This script is used to manage the backend infrastructure for the orgname application using Terraform.
# It supports operations to deploy and destroy the backend infrastructure in two environments (dev, prod).

# Usage:
#   ./manage_backend.sh [options]
#
# Options:
#   -e, --environment      Select the environment (dev, prod)
#   -o, --operation        Select operation (deploy, destroy)
#   -h, --help             Show this help message
#
# If no options are provided, the script will prompt the user to select the environment and operation interactively.

# Script Structure:
# 1. Logging Function: Enhanced color-coded logging for different log levels (INFO, WARN, ERROR, DEBUG).
# 2. AWS Profile and Login: Function to set AWS profile based on the environment and login using AWS SSO.
# 3. Terraform Initialization: Function to initialize Terraform with the appropriate backend configuration.
# 4. Read Backend Config: Function to dynamically read S3 bucket and DynamoDB table configuration from the backend configuration file.
# 5. Deploy Backend: Function to deploy the tfState backend infrastructure using Terraform.
# 6. Destroy Backend: Function to destroy the tfState backend infrastructure, including deleting S3 bucket and DynamoDB table.
# 7. Usage Function: Function to display the usage information for the script.
# 8. Argument Parsing: Function to parse command-line arguments and prompt the user for input if necessary.
# 9. Main Function: Main entry point of the script that orchestrates the execution based on the provided options.

set -euo pipefail

declare environment=""
declare operation=""
declare s3_bucket
declare dynamodb_table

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

# Source the common AWS profile and login function
source ./aws_profile_login.sh

initialize_terraform() {
    if [ "$environment" == "prod" ]; then
        terraform init -reconfigure -backend-config="backend_config/prod.tfbackend"
    else
        terraform init -reconfigure -backend-config="backend_config/non_prod.tfbackend"
    fi
}

read_backend_config() {
    local backend_config_file
    if [ "$environment" == "prod" ]; then
        backend_config_file="backend_config/prod.tfbackend"
    else
        backend_config_file="backend_config/non_prod.tfbackend"
    fi

    s3_bucket=$(grep -E '^bucket\s*=\s*' "$backend_config_file" | awk -F= '{print $2}' | tr -d ' "')
    dynamodb_table=$(grep -E '^dynamodb_table\s*=\s*' "$backend_config_file" | awk -F= '{print $2}' | tr -d ' "')

    log "INFO" "Reading backend configuration from $backend_config_file"
    log "INFO" "S3 bucket: $s3_bucket"
    log "INFO" "DynamoDB table: $dynamodb_table"
}

deploy_backend() {
    log "INFO" "Setting up Terraform backend for $environment environment"

    if [[ -f "backend.tf" ]]; then
        mv "backend.tf" "backend.tf.bak"
        trap 'mv "backend.tf.bak" "backend.tf"' EXIT
    fi

    # Initialize Terraform with local backend
    rm -rf .terraform*
    rm -rf terraform.lock.*
    rm -rf terraform.tfstate*
    terraform init -reconfigure
    terraform workspace select -or-create "$environment"
    terraform apply -target="module.backend" -auto-approve

    if [[ -f "backend.tf.bak" ]]; then
        mv "backend.tf.bak" "backend.tf"
        trap - EXIT
    fi

    # Reinitialize Terraform with remote/S3 backend and migrate state
    initialize_terraform
}

destroy_backend() {
    log "INFO" "Tearing down Terraform backend for $environment environment"

    read_backend_config

    log "INFO" "Deleting all versions of all objects from S3 bucket: $s3_bucket"
    versions=$(aws s3api list-object-versions --bucket "$s3_bucket" --query='{Objects: Versions[].{Key:Key,VersionId:VersionId}}' 2>&1) || log "ERROR" "Failed to list object versions for bucket $s3_bucket: $versions"
    if [ -n "$versions" ]; then
        delete_output=$(aws s3api delete-objects --bucket "$s3_bucket" --delete "$versions" 2>&1) || log "ERROR" "Failed to delete object versions for bucket $s3_bucket: $delete_output"
    fi

    log "INFO" "Deleting all delete markers from S3 bucket: $s3_bucket"
    delete_markers=$(aws s3api list-object-versions --bucket "$s3_bucket" --query='{Objects: DeleteMarkers[].{Key:Key,VersionId:VersionId}}' 2>&1) || log "ERROR" "Failed to list delete markers for bucket $s3_bucket: $delete_markers"
    if [ -n "$delete_markers" ]; then
        delete_output=$(aws s3api delete-objects --bucket "$s3_bucket" --delete "$delete_markers" 2>&1) || log "ERROR" "Failed to delete delete markers for bucket $s3_bucket: $delete_output"
    fi

    log "INFO" "Deleting S3 bucket: $s3_bucket"
    delete_bucket_output=$(aws s3api delete-bucket --bucket "$s3_bucket" 2>&1) || log "ERROR" "Failed to delete bucket $s3_bucket: $delete_bucket_output"

    log "INFO" "Deleting DynamoDB table: $dynamodb_table"
    delete_table_output=$(aws dynamodb delete-table --table-name "$dynamodb_table" 2>&1) || log "ERROR" "Failed to delete DynamoDB table $dynamodb_table: $delete_table_output"

    rm -rf .terraform*
    rm -rf terraform.lock.*
    rm -rf terraform.tfstate*
}

usage() {
    cat <<EOF
Usage: $0 [options]

Options:
    -e, --environment      Select the environment (dev, prod)
    -o, --operation        Select operation (deploy, destroy)
    -h, --help             Show this help message"

EOF
}

parse_args() {
    while [[ $# -gt 0 ]]; do
        case $1 in
        -e | --environment)
            environment="$2"
            shift
            shift
            ;;
        -o | --operation)
            operation="$2"
            shift
            shift
            ;;
        -h | --help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            usage
            exit 1
            ;;
        esac
    done

    if [[ -z "$environment" ]]; then
        echo "Select the environment by entering 1 or 2:"
        select env in "dev" "prod"; do
            case $env in
            dev|prod)
                environment=$env
                break
                ;;
            *)
                echo "Invalid option. Please select 'dev' or 'prod'."
                ;;
            esac
        done
    fi

    if [[ -z "$operation" ]]; then
        echo "Select the operation by entering 1 or 2:"
        select act in "deploy" "destroy"; do
            case $act in
            deploy|destroy)
                operation=$act
                break
                ;;
            *)
                echo "Invalid option. Please select 'deploy' or 'destroy'."
                ;;
            esac
        done
    fi
}

main() {
    usage
    parse_args "$@"

    if [[ "$environment" != "prod" && "$environment" != "dev" ]]; then
        log "ERROR" "Invalid environment. Please use 'dev' or 'prod'."
        exit 1
    fi

    if [[ "$operation" != "deploy" && "$operation" != "destroy" ]]; then
        log "ERROR" "Invalid operation. Please use 'deploy' or 'destroy'."
        exit 1
    fi

    set_aws_profile_and_login

    if [ "$operation" == "deploy" ]; then
        deploy_backend
    elif [ "$operation" == "destroy" ]; then
        destroy_backend
    fi
}

main "$@"