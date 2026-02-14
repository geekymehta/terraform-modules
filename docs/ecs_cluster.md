# ECS Cluster Module

This Terraform module deploys a fully configured Amazon ECS cluster with networking, capacity providers, Auto Scaling groups, an Application Load Balancer, chat and WebSocket services, DNS records, ACM certificates, and CloudWatch alarms.

## Prerequisites

- Remote terraform backend for centralized state management (to be deployed using manage_backend.sh) 
- An existing ECR repository for storing container images

## Features

- Creates a VPC with subnets across multiple Availability Zones
- Configures security groups for ALB and ECS instances
- Provisions an ECS cluster with capacity providers backed by Auto Scaling Groups
- Deploys chat and WebSocket application services
- Sets up an Application Load Balancer (HTTPS + optional HTTP-to-HTTPS redirect)
- Configures ACM certificates for service domains
- Defines CloudWatch alarms and SNS notifications for ECS service health, and apautoscalling policies
- Supports environment-specific configuration via Terraform workspaces (dev, uat, prod)

## Key  ECS Service Config
### Chat Service (PROD)
 - Instance type - t4g.medium (2vCPU, 4gbRAM)
 - Instance architecture - arm64 (gravitron)
 - Max Instance Count - 400 
 - Max Task Count - 800

### Websocket Service (PROD)
 - Instance type - t4g.small (2vCPU, 2gbRAM)
 - Instance architecture - arm64 (gravitron)
 - Max Instance Count - 15 
 - Max Task Count - 30

## Usage

We can deploy a new ecs cluster or update if already existing using `manage_infra.sh` script.
For more details, refer [README.md](docs/README.md)