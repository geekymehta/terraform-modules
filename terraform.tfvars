vpc_cidr                      = "10.0.0.0/16"
az_count                      = 6
allowed_ingress_cidr_alb      = ["0.0.0.0/0"]
service_name_prefix           = "appname-server"
chat_service_name_prefix      = "appname-chat-server"
websocket_service_name_prefix = "appname-websocket-server"
aws_region                    = "us-east-1"

# Dev testing: point Prometheus agent sidecar to an existing AMP workspace (SigV4 remote_write).
amp_workspace_id_override = "ws-c37b1286-59d6-457c-8fbb-8753c3c3997e"

# Datadog AWS Integration Configuration
# datadog_external_id = "your-datadog-external-id-here" # Uncomment and set your Datadog external ID
# datadog_filter_tags = ["env:production", "service:appname"] # Optional: Filter EC2 instances by tags
# datadog_host_tags   = ["env:production", "service:appname"] # Optional: Add tags to all hosts and metrics
