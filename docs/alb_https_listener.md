## ALB HTTPS Listener Module

This Terraform module configures an HTTPS listener for the orgname Backend Infrastructure Application Load Balancer (ALB), including routing rules for chat and websocket service.

### Overview

This module creates:
*   An HTTPS listener on port 443 with SSL/TLS termination
*   Listener rules to route traffic to different ECS services:
    *   **Chat Service**: Routes based on path patterns (e.g., `/chat/*`)
    *   **WebSocket Service**: Default routing for WebSocket connections
    *   **Legacy WebSocket Service**: Host-based routing for old WebSocket domain

### Prerequisites

This module requires the following resources, typically created by the `ecs_cluster` module:

1.  **Application Load Balancer (ALB):** An existing ALB to attach the HTTPS listener to.
2.  **SSL/TLS Certificates:** Certificates managed by AWS Certificate Manager (ACM) for SSL/TLS termination.
3.  **Target Groups:** ECS target groups for:
    *   Chat service
    *   WebSocket service (new)
    *   WebSocket service (legacy)

### Configuration Steps

1.  **Deploy with ECS Cluster:** This module is typically deployed as part of the main infrastructure:
    ```bash
    ./manage_infra.sh -e dev -o deploy -t ecs_cluster -ci
    ```

2.  **Module Integration:** The module is called from the root with following ECS cluster configuration as inputs:
    *   ALB ARN from the load balancer resource
    *   Certificate ARNs for SSL/TLS
    *   Target group ARNs from ECS services
    *   Domain names and routing patterns

### Routing Rules

The module creates the following listener rules with priority-based routing:

1.  **Priority 10 - Chat Service Route:**
    *   **Condition:** Path pattern matching (e.g., `/api/chat/*`, `/api/users/*`)
    *   **Action:** Forward to chat service target group
    *   **Use Case:** REST API endpoints for chat functionality

2.  **Priority 20 - Legacy WebSocket Route:**
    *   **Condition:** Host header matching old websocket domain
    *   **Action:** Forward to old websocket service target group
    *   **Use Case:** Backward compatibility for existing WebSocket connections

3.  **Default Action - New WebSocket Route:**
    *   **Condition:** All other traffic (lowest priority)
    *   **Action:** Forward to new websocket service target group
    *   **Use Case:** New WebSocket connections and default routing

### SSL/TLS Configuration

*   **Protocol:** HTTPS only (port 443)
*   **Certificate Management:** 
    *   Primary certificate attached to the listener
    *   Additional certificate for extended subdomain coverage
    *   Managed through AWS Certificates Manager (ACM)
*   **Security:** All HTTP traffic should be redirected to HTTPS at the ALB level

### Module Outputs

This module creates the following resources but does not expose outputs:
*   HTTPS listener on the ALB
*   Listener certificate associations
*   Path-based and host-based routing rules

### Integration with ECS Cluster

This module is designed to work in coherent with the `ecs_cluster` module:

1.  **ALB Integration:** Uses the ALB created by the ECS cluster
2.  **Target Group Integration:** Routes to target groups created for ECS services
3.  **Certificate Integration:** Uses ACM certificates managed in the main infrastructure
4.  **Service Discovery:** Enables proper routing between different microservices
