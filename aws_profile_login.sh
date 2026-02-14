#!/bin/bash

set_aws_profile_and_login() {
    if [ "$environment" == "prod" ]; then
        export AWS_PROFILE="appname-prod"
    else
        export AWS_PROFILE="appname-dev"
    fi

    if aws sts get-caller-identity &>/dev/null; then
        log "INFO" "Already logged in with profile $AWS_PROFILE"
    else
        log "INFO" "Logging in with profile $AWS_PROFILE"
        aws sso login
    fi
}
