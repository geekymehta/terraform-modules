#!/bin/bash

# This script manages SSH key pairs for different environments (dev, uat, prod) 
# for the ECS Cluster application. It supports operations to create, retrieve, 
# and delete SSH key pairs, and stores them securely in an S3 bucket, 
# this is the same bucket that we are using for tf state management.

# Usage:
#   ./manage_ssh_key_pair.sh [options]
#
# Options:
#   -e, --environment     Select the environment (dev, uat, prod)
#   -o, --operation       Select operation (get, create, delete)
#   -h, --help            Show help message
#
# If no environment or operation is provided, the script will prompt the user to select them interactively.

# Script Structure:
# 1. Logging Function: Enhanced logging with color-coded messages.
# 2. Global Variables: Declaration of common variables used throughout the script.
# 3. read_backend_config: Reads backend configuration to determine the S3 bucket.
# 4. set_aws_profile_and_login: Sets the AWS profile based on the environment and logs in.
# 5. retrieve_key_pair: Retrieves the SSH key pair from the S3 bucket if it exists.
# 6. create_key_pair: Creates a new SSH key pair, saves it locally, and uploads it to the S3 bucket.
# 7. delete_key_pair: Deletes the SSH key pair from both the S3 bucket and EC2.
# 8. usage: Displays the usage information for the script.
# 9. parse_args: Parses command-line arguments and prompts the user if necessary.
# 10. main: Main function that orchestrates the script execution based on the provided arguments.

set -euo pipefail

declare environment=""
declare operation=""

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

# Define common variables globally
keyPairName=""
pemFilePath=""
s3Key=""
s3Bucket=""

read_backend_config() {
    local backend_config_file
    if [ "$environment" == "prod" ]; then
        backend_config_file="backend_config/prod.tfbackend"
    else
        backend_config_file="backend_config/non_prod.tfbackend"
    fi

    s3Bucket=$(grep -E '^bucket\s*=\s*' "$backend_config_file" | awk -F= '{print $2}' | tr -d ' "')

    log "INFO" "Reading backend configuration from $backend_config_file"
    log "INFO" "S3 bucket: $s3Bucket"
}

# Source the common AWS profile and login function
source ./aws_profile_login.sh

retrieve_key_pair() {
    # Check if the key already exists locally
    if [ -f "$pemFilePath" ]; then
        log "INFO" "Key pair already exists: $keyPairName"
        exit 0
    fi

    # Check if the key exists in S3 bucket
    log "INFO" "Checking if key pair exists in S3 bucket: $s3Bucket"
    if ! aws s3 ls "s3://$s3Bucket/$s3Key" &>/dev/null; then
        log "ERROR" "Key pair $keyPairName does not exist in the S3 bucket: $s3Bucket."
        exit 1
    fi

    # If the key exists in S3, retrieve it
    log "INFO" "Retrieving key pair from S3 bucket: $s3Bucket"
    aws s3 cp "s3://$s3Bucket/$s3Key" "$pemFilePath"
    
    chmod 600 "$pemFilePath"
    log "INFO" "Key pair saved to: $pemFilePath"
}

create_key_pair() {
    if aws ec2 describe-key-pairs --key-names "$keyPairName" --query 'KeyPairs[0].KeyName' --output text &>/dev/null; then
        log "INFO" "Key pair already exists: $keyPairName"
        exit 0
    fi

    log "INFO" "Creating key pair: $keyPairName"
    keyPairMaterial=$(aws ec2 create-key-pair --key-name "$keyPairName" --query 'KeyMaterial' --output text)

    # Save the key to a temporary file
    echo "$keyPairMaterial" > "$pemFilePath"
    chmod 600 "$pemFilePath"
    log "INFO" "Key pair saved to: $pemFilePath"

    # Upload the key to S3 with server-side encryption
    log "INFO" "Uploading key pair to S3 bucket: $s3Bucket"
    aws s3 cp "$pemFilePath" "s3://$s3Bucket/$s3Key" --sse
    log "INFO" "Key pair uploaded to S3 at: s3://$s3Bucket/$s3Key"

    # Clean up the local key file
    rm "$pemFilePath"
}

delete_key_pair() {
    # Check if the key exists in S3 bucket
    log "INFO" "Checking if key pair exists in S3 bucket: $s3Bucket"
    if ! aws s3 ls "s3://$s3Bucket/$s3Key" &>/dev/null; then
        log "INFO" "Key pair $keyPairName does not exist in the S3 bucket: $s3Bucket."
    else
        # Delete the key from S3
        log "INFO" "Deleting key pair from S3 bucket: $s3Bucket"
        aws s3 rm "s3://$s3Bucket/$s3Key"
        log "INFO" "Key pair deleted from S3: s3://$s3Bucket/$s3Key"
    fi

    # Check if the key exists in EC2
    if aws ec2 describe-key-pairs --key-names "$keyPairName" --query 'KeyPairs[0].KeyName' --output text &>/dev/null; then
        # Delete the key pair from EC2
        log "INFO" "Deleting key pair from EC2: $keyPairName"
        aws ec2 delete-key-pair --key-name "$keyPairName"
        log "INFO" "Key pair deleted from EC2: $keyPairName"
    else
        log "INFO" "Key pair $keyPairName does not exist in EC2."
    fi

    # Clean up the local key file if it exists
    if [ -f "$pemFilePath" ]; then
        log "INFO" "Deleting local key pair file: $pemFilePath"
        rm "$pemFilePath"
        log "INFO" "Local key pair file deleted: $pemFilePath"
    fi
}

usage() {
    cat <<EOF
Usage: $0 [options]

Options:
  -e, --environment     Select the environment (dev, uat, prod)
  -o, --operation       Select operation (get, create, delete)
  -h, --help            Show this help message"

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
        echo "Select the environment by entering 1, 2, or 3:"
        select env in "dev" "uat" "prod"; do
            case $env in
            dev|prod|uat)
                environment=$env
                break
                ;;
            *)
                echo "Invalid option. Please select 'dev', 'uat', or 'prod'."
                ;;
            esac
        done
    fi

    if [[ -z "$operation" ]]; then
        echo "Select the operation by entering 1, 2, or 3:"
        select act in "get" "create" "delete"; do
            case $act in
            get|create|delete)
                operation=$act
                break
                ;;
            *)
                echo "Invalid option. Please select 'get', 'create', or 'delete'."
                ;;
            esac
        done
    fi
}

main() {
    usage
    parse_args "$@"

    if [[ "$environment" != "prod" && "$environment" != "dev" && "$environment" != "uat" ]]; then
        log "ERROR" "Invalid environment. Please use 'dev', 'uat', or 'prod'."
        exit 1
    fi

    if [[ "$operation" != "get" && "$operation" != "create" && "$operation" != "delete" ]]; then
        log "ERROR" "Invalid operation. Please use 'get', 'create', or 'delete'."
        exit 1
    fi

    keyPairName="appname-server-$environment"
    pemFilePath="./$keyPairName.pem"
    s3Key="ssh-key-pair/$keyPairName.pem"

    set_aws_profile_and_login
    read_backend_config

    if [ "$operation" == "get" ]; then
        retrieve_key_pair
    elif [ "$operation" == "create" ]; then
        create_key_pair
    elif [ "$operation" == "delete" ]; then
        delete_key_pair
    fi
}

main "$@"