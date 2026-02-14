# Scalable Backend Infrastructure on AWS ECS

> **Production-grade AWS infrastructure for multi-microservices architecture** — built with reusable Terraform modules, YAML-driven service configuration, and comprehensive observability.

---

## Table of Contents

- [Architecture Overview](#architecture-overview)
- [The Microservice Module — One Module, Many Services](#the-microservice-module--one-module-many-services)
  - [How It Works](#how-it-works)
  - [Adding a New Microservice](#adding-a-new-microservice)
  - [What the Module Provisions](#what-the-module-provisions)
  - [Deployed Microservices](#deployed-microservices)
- [Monitoring & Observability](#monitoring--observability)
  - [CloudWatch Alarms (Per-Service)](#cloudwatch-alarms-per-service)
  - [Prometheus + AMP (Metrics Pipeline)](#prometheus--amp-metrics-pipeline)
  - [Log Shipping (Axiom via FireLens)](#log-shipping-axiom-via-firelens)
  - [External Service Monitoring](#external-service-monitoring)
  - [Alert Routing](#alert-routing)
- [Repository Structure](#repository-structure)
- [Prerequisites](#prerequisites)
- [Deployment Steps](#deployment-steps)
- [Destroy Steps](#destroy-steps)
- [Frequent Errors](#frequent-errors)
- [Troubleshooting](#troubleshooting)

---

## Architecture Overview

```mermaid
graph TB
    subgraph Internet
        Users["Users / Clients"]
        CF["Cloudflare DNS"]
    end

    subgraph AWS["AWS Account"]
        subgraph VPC["VPC (Public + Private Subnets)"]
            subgraph PublicSubnets["Public Subnets"]
                ALB["Application Load Balancer"]
                NAT["NAT Gateway"]
            end

            subgraph PrivateSubnets["Private Subnets"]
                subgraph ECSCluster["ECS Cluster"]
                    Chat["Chat Service<br/>(up to 150 tasks)"]
                    WS["WebSocket Service<br/>(up to 500 tasks)"]
                    Embed["Embedding Service<br/>(up to 80 tasks)"]
                    Kinesis["Kinesis Consumer<br/>(singleton)"]
                    Platform["Internal Developer Platform Service<br/>(Backstage)"]
                end

                subgraph MonitoringStack["Monitoring Stack"]
                    Exporter["Typesense Exporter"]
                    PromAgent["Prometheus Agent"]
                end
            end
        end

        ECR["ECR<br/>(Container Registry)"]
        SM["Secrets Manager"]
        AMP["Amazon Managed<br/>Prometheus"]
        CW["CloudWatch<br/>Alarms"]
        SNS["SNS Topic"]
        Chatbot["AWS Chatbot<br/>(Slack)"]
        S3["S3<br/>(TF State)"]
        DDB["DynamoDB<br/>(State Lock)"]
    end

    subgraph ExternalServices["External Services"]
        Typesense["Typesense Cloud"]
        Axiom["Axiom<br/>(Log Analytics)"]
        Grafana["Grafana<br/>(Dashboards)"]
    end

    Users -->|HTTPS| CF -->|Proxy| ALB
    ALB -->|Path/Host routing| Chat
    ALB -->|Path/Host routing| WS
    ALB -->|Path/Host routing| Embed
    ALB -->|Path/Host routing| Platform

    NAT -->|Outbound| Kinesis
    NAT -->|Outbound| MonitoringStack

    ECSCluster -->|Pull images| ECR
    ECSCluster -->|Fetch secrets| SM
    Chat -->|Logs via FireLens| Axiom
    WS -->|Logs via FireLens| Axiom
    Embed -->|Logs via FireLens| Axiom
    Kinesis -->|Logs via FireLens| Axiom

    Chat -.->|Prometheus sidecar| AMP
    Kinesis -.->|Prometheus sidecar| AMP
    PromAgent -->|Remote write| AMP
    Exporter -->|Scrape| Typesense
    AMP -->|Query| Grafana

    CW -->|Alarm| SNS -->|Notify| Chatbot
```

### Key Design Decisions

| Decision | Rationale |
|---|---|
| **ECS on EC2** (not Fargate) | Cost optimization at high scale, binpack placement strategy, Graviton ARM64 instances |
| **Private subnets + NAT** | ECS instances have no public IPs; outbound traffic routes through NAT gateway |
| **Bridge networking** | Dynamic port mapping via ALB, sidecar linking via Docker `links` |
| **YAML-driven configs** | Declarative service definitions per environment, no HCL duplication |
| **Workspace-per-environment** | `dev`, `uat`, `prod` — each workspace resolves its own config from the same YAML |

---

## The Microservice Module — One Module, Many Services

The heart of this repository is the **`microservice_module/`** — a single, reusable Terraform module that provisions an _entire_ ECS microservice stack. Instead of duplicating Terraform code for each service, we call the **same module** with different parameters driven by simple YAML configuration files.

### How It Works

```mermaid
flowchart LR
    subgraph YAMLConfigs["microservice_configs/"]
        Y1["chat_service.yaml"]
        Y2["websocket_service.yaml"]
        Y3["embedding_service.yaml"]
        Y4["kinesis_consumer.yaml"]
        Y5["platform_backstage.yaml"]
    end

    subgraph Locals["locals.tf"]
        Merge["Decode YAMLs<br/>→ Merge common +<br/>env-specific params<br/>→ Filter by workspace"]
    end

    subgraph Module["microservice_module/"]
        TG["Target Group"]
        LR["ALB Listener Rule"]
        TD["Task Definition"]
        SVC["ECS Service"]
        ASG["Auto Scaling Group"]
        CP["Capacity Provider"]
        IAM["IAM Roles"]
        CWA["CloudWatch Alarms"]
        CERT["ACM Certificates"]
        DNS["Cloudflare DNS"]
    end

    Y1 & Y2 & Y3 & Y4 & Y5 --> Merge
    Merge -->|"for_each = local.merged_microservices"| Module
```

**The pattern:**

```hcl
# main.tf — that's it, all 5 services from one block
module "microservices" {
  source   = "./microservice_module"
  for_each = local.merged_microservices   # ← auto-discovered from YAML files

  # Common infra (VPC, ALB, IAM) passed once
  vpc_id     = data.terraform_remote_state.platform.outputs.vpc_id
  ecs_alb_arn = data.terraform_remote_state.platform.outputs.alb_arn
  # ...

  # Service-specific params resolved from each YAML
  service_name_prefix = each.value.service_name_prefix
  task_cpu            = each.value.task_cpu
  task_memory         = each.value.task_memory
  instance_type       = each.value.instance_type
  # ... 40+ configurable parameters
}
```

Each YAML config uses a **common + environment override** pattern:

```yaml
# microservice_configs/chat_service.yaml
microservices:
  chat:
    service_name_prefix: "appname-chat-server"
    environments:
      dev:
        task_cpu: 1920
        instance_type: "t4g.medium"
        min_service_capacity: 1
      prod:
        task_cpu: 3584
        instance_type: "c8g.xlarge"
        min_service_capacity: 30
        enable_amp_metrics_sidecar: true
        log_router:
          enabled: true
```

### Adding a New Microservice

To deploy a brand-new microservice, **no Terraform code changes are needed**. Simply:

1. Create a YAML file in `microservice_configs/`:

    ```yaml
    # microservice_configs/my_new_service.yaml
    microservices:
      my_service:
        service_name_prefix: "appname-my-service"
        environments:
          dev:
            task_cpu: 1024
            task_memory: 2048
            instance_type: "t4g.small"
            min_service_capacity: 1
            max_service_capacity: 5
            ecs_instance_min_capacity: 1
            ecs_instance_max_capacity: 5
            health_check_path: "/health"
            path_pattern: ["/my-service*"]
            container_port: 3000
    ```

2. Add the image tag variable in `variables.tf` and `locals.tf`
3. Run `terraform plan` — Terraform will show the new service resources to create
4. Run `terraform apply`

### What the Module Provisions

Each instantiation of `microservice_module` creates the following per-service:

| Resource | Description |
|---|---|
| **ECS Service** | Managed service with deployment circuit breaker and rollback |
| **Task Definition** | ARM64/EC2 container with optional sidecars (log router, Prometheus agent) |
| **Capacity Provider** | Dedicated ASG with managed scaling and termination protection |
| **Auto Scaling Group** | EC2 instances (Graviton) with per-service instance type selection |
| **Target Group** | Health-checked ALB target group (optional — disabled for non-HTTP services) |
| **ALB Listener Rule** | Path-based or host-based routing (optional) |
| **IAM Roles** | Dedicated task role with optional custom policies and managed policy attachment |
| **CloudWatch Alarms** | CPU, memory, task count, 5xx errors, traffic anomalies, response time |
| **Autoscaling Policies** | CPU target tracking + step scaling for CPU and memory thresholds |
| **ACM Certificates** | Optional per-service SSL certificates for custom domains |
| **Cloudflare DNS** | Optional DNS record management for services with custom domains |

### Deployed Microservices

| Service | Key | ALB Routing | Environments | Prod Scale |
|---|---|---|---|---|
| **Chat** | `chat` | Path: `/chat*`, `/conversation-image*` | dev, uat, prod | 30–150 tasks on `c8g.xlarge` |
| **WebSocket** | `websocket` | Path: `/socket.io*`, `/ws*` | dev, uat, prod | 2–500 tasks on `c8g.large` |
| **Embedding** | `embedding` | Host: `embeddings.api.com` | prod only | 8–80 tasks on `c8g.xlarge` |
| **Kinesis Consumer** | `kinesis_consumer` | None (no ALB) | dev, uat, prod | Singleton (1 task) on `c8g.2xlarge` |
| **Internal Developer Platform** | `platform_backstage` | Host: `platform.orgname.ai` | dev only | 1–5 tasks on `t4g.small` |

> [!NOTE]
> The Kinesis Consumer is a **singleton service** with `deployment_minimum_healthy_percent: 0` and `deployment_maximum_percent: 100` to enforce stop-before-start deployments. This prevents concurrent instances from corrupting the in-memory aggregation state.

---

## Monitoring & Observability

The infrastructure has a multi-layered observability stack covering metrics, logs, alarms, and external service monitoring.

```mermaid
graph LR
    subgraph DataSources["Data Sources"]
        ECS["ECS Services<br/>(CPU, Memory, Tasks)"]
        ALBMetrics["ALB<br/>(5xx, Latency, Traffic)"]
        AppMetrics["App /metrics<br/>(Custom Prometheus)"]
        TSense["Typesense Cloud"]
        Logs["Container Logs"]
    end

    subgraph Processing["Processing"]
        CW["CloudWatch<br/>Alarms"]
        Prom["Prometheus<br/>Agent Sidecar"]
        Exporter["Typesense<br/>Exporter"]
        FluentBit["Fluent Bit<br/>(FireLens)"]
    end

    subgraph Storage["Storage & Routing"]
        AMP["Amazon Managed<br/>Prometheus"]
        Axiom["Axiom"]
        SNS["SNS Topic"]
    end

    subgraph Visualization["Visualization"]
        Grafana["Grafana<br/>Dashboards"]
        Slack["Slack<br/>(AWS Chatbot)"]
    end

    ECS --> CW
    ALBMetrics --> CW
    CW --> SNS --> Slack

    AppMetrics --> Prom --> AMP --> Grafana
    TSense --> Exporter --> Prom

    Logs --> FluentBit --> Axiom
```

### CloudWatch Alarms (Per-Service)

Every microservice automatically gets CloudWatch alarms provisioned by the module. These are toggled via YAML config flags:

| Alarm | Trigger | Environment | Action |
|---|---|---|---|
| **High Memory (≥90%)** | 10 min sustained | prod | SNS notification |
| **Memory Scale-Out (≥80%)** | 2 min sustained | all | Scale out +1 task |
| **Memory Scale-Out (≥90%)** | 2 min sustained | all | Scale out +2 tasks |
| **High CPU (≥90%)** | 10 min sustained | prod | SNS notification |
| **CPU Scale-Out (≥70%)** | 1 min sustained | all | Scale out +1 task |
| **CPU Scale-Out (≥90%)** | 1 min sustained | all | Scale out +2 tasks |
| **Task Count Low** | Below threshold for 2 min | configurable | SNS notification |
| **Task Count High** | Above threshold for 10 min | configurable | SNS notification |
| **No Healthy Targets** | 0 healthy hosts | all (with ALB) | SNS notification |
| **5xx Error Rate >10%** | 2 min sustained | prod | SNS notification |
| **5xx Error Count** | Absolute threshold, 2/3 datapoints in 15 min | prod | SNS notification |
| **Traffic Drop (Anomaly)** | ML-based anomaly detection, 10 eval periods | prod | SNS notification |
| **Traffic Drop (Threshold)** | Below absolute threshold | prod | SNS notification |
| **High Response Time (>15s)** | 5 min sustained (chat only) | prod | SNS notification |
| **Unhealthy Tasks (>3)** | 2 min sustained (chat only) | prod | SNS notification |
| **ASG Capacity ≥90%** | 3 min sustained | configurable | SNS notification |

### Prometheus + AMP (Metrics Pipeline)

Application-level metrics are collected via a **Prometheus Agent sidecar** injected into ECS task definitions:

- The sidecar scrapes the application's `/metrics` endpoint
- Metrics are remote-written to **Amazon Managed Prometheus (AMP)** using SigV4 authentication
- AMP is provisioned only in `prod` via the `/amp` module
- Currently enabled for: **Chat Service**, **Kinesis Consumer**

The sidecar is added automatically when `enable_amp_metrics_sidecar: true` is set in the YAML config — no module changes needed.

### Log Shipping (Axiom via FireLens)

Production services use **Fluent Bit** (AWS FireLens) as a log router sidecar:

- Container logs are shipped to **Axiom** for centralized log analytics
- Enabled per-service via the `log_router.enabled` flag in YAML config
- The log router container is injected as a non-essential sidecar in the task definition
- Falls back to **CloudWatch Logs** when FireLens is disabled (dev/uat defaults)

### External Service Monitoring

The **`/monitoring` module** provides a dedicated ECS service for scraping external Prometheus exporters — separate from the microservice module since it has no ALB integration:

| Component | Description |
|---|---|
| **Typesense Exporter** | Scrapes all Typesense Cloud nodes via custom exporter image |
| **Prometheus Agent** | Pushes scraped metrics to AMP |
| **Config** | Driven by `monitoring_config.yaml` with per-environment settings |

```yaml
# monitoring_config.yaml
targets:
  typesense:
    environments:
      prod:
        enabled: true
        typesense_hosts:
          - "node1.a1.typesense.net"
          - "node2.a1.typesense.net"
          # ...
```

The monitoring module is designed to be **generic** and reusable for any Prometheus exporter:
- Redis → `redis_exporter`
- PostgreSQL → `postgres_exporter`
- ElasticSearch → `elasticsearch_exporter`

### Alert Routing

All CloudWatch alarms route to a shared **SNS topic** → **AWS Chatbot** → **Slack** channel, providing instant team notifications for infrastructure incidents.

---

## Repository Structure

```
terraform-module/
├── main.tf                      # Root module — wires all modules together
├── locals.tf                    # YAML config loading & merging logic
├── variables.tf                 # Root-level input variables
├── output.tf                    # Root-level outputs
├── provider.tf                  # AWS provider configuration
├── backend.tf                   # Remote state backend reference
├── terraform.tfvars             # Default variable values
│
├── microservice_module/         # ⭐ Reusable module — one instance per service
│   ├── ecs_service.tf           #    ECS service with circuit breaker
│   ├── task_definition.tf       #    Container defs + optional sidecars
│   ├── capacity_provider.tf     #    ASG-backed capacity provider
│   ├── autoscaling_policies.tf  #    CPU/memory scaling policies
│   ├── alb_listener.tf          #    ALB listener rules (path/host routing)
│   ├── target_group.tf          #    Health-checked target group
│   ├── cloudwatch.tf            #    14+ alarm definitions
│   ├── certificate.tf           #    Optional ACM certificate
│   ├── dns.tf                   #    Optional Cloudflare DNS
│   ├── iam.tf                   #    Task role + custom policies
│   ├── locals.tf                #    Internal computed values
│   ├── variables.tf             #    40+ configurable parameters
│   └── data.tf                  #    Data source lookups
│
├── microservice_configs/        # YAML service definitions
│   ├── chat_service.yaml        #    Chat service (dev/uat/prod)
│   ├── websocket_service.yaml   #    WebSocket service (dev/uat/prod)
│   ├── embedding_service.yaml   #    Embedding service (prod)
│   ├── kinesis_consumer.yaml    #    Kinesis consumer (dev/uat/prod)
│   ├── platform_backstage.yaml    #    Internal Developer Platform / Backstage (dev)
│   └── custom_iam_policies/     #    Per-service IAM policy templates
│
├── ecs_cluster/                 # Shared ECS cluster + ALB + security groups
├── vpc/                         # VPC with public/private subnets + NAT
├── monitoring/                  # External service monitoring (Typesense → AMP)
├── amp/                         # Amazon Managed Prometheus workspace (prod)
├── aws_chatbot/                 # Slack notifications via AWS Chatbot
├── ecr/                         # ECR container registry
├── backend/                     # S3 + DynamoDB for Terraform state
├── github_oidc/                 # GitHub Actions OIDC provider for CI/CD
├── reverse_proxy_ec2/           # Reverse proxy EC2 instance
├── backend_config/              # Backend service deployment configs
│
├── monitoring_config.yaml       # Monitoring target configuration
├── manage_infra.sh              # Infrastructure management script
├── manage_backend.sh            # Backend state management script
├── manage_ssh_key_pair.sh       # SSH key pair management script
└── .github/workflows/           # CI/CD pipeline definitions
```

---

## Prerequisites

- [Terraform](https://www.terraform.io/downloads.html) v1.5+
- [AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html) with configured credentials
- Access to an AWS account with sufficient permissions to create and manage ECS, ALB, ECR, VPC, and related resources

---

## Deployment Steps

### Step 1: Setup Remote Backend for Managing State File

1. **Clone the Repository**:

    ```bash
    git clone https://github.com/your-repo/orgname-backend-infrastructure.git
    cd orgname-backend-infrastructure
    ```

2. **Initialize the Remote Backend**:
    > Follow this step only if the TF state management backend is not already created.

    ```bash
    chmod +x manage_backend.sh
    ./manage_backend.sh -e <environment_name> -o <operation>
    ```
    - `<environment_name>` can be `dev` or `prod` only.
    - `<operation>` can be `deploy` or `destroy`.

### Step 2: Create SSH Keypair

```bash
chmod +x manage_ssh_key_pair.sh
./manage_ssh_key_pair.sh -e <environment> -o create
```

| Option | Description |
|---|---|
| `-e, --environment` | Select the environment (`dev`, `uat`, `prod`) |
| `-o, --operation` | Select operation (`get`, `create`, `delete`) |
| `-h, --help` | Show help message |

> [!WARNING]
> SSH keypairs are stored in the same S3 bucket used for TF state management. Deleting the bucket will also delete the key pairs.

### Step 3: Deploy ECR Repository and ECS Cluster

```bash
chmod +x manage_infra.sh

# Deploy ECR repository
./manage_infra.sh -e <environment> -o deploy -t ecr

# Deploy ECS cluster
./manage_infra.sh -e <environment> -o deploy -t ecs_cluster -it <image-tag>

# (Optional) Deploy Cloudwatch log group for debugging
./manage_infra.sh -e <environment> -o deploy -t cloudwatch_log_group
```

| Option | Description |
|---|---|
| `-e, --environment` | Select the environment (`dev`, `prod`, `uat`, `custom`) |
| `-o, --operation` | Select operation (`deploy`, `destroy`) |
| `-t, --target` | Select target (`ecr`, `ecs_cluster`, `alb_https_listener`, `cloudwatch_log_group`) |
| `-it, --image-tag` | Docker image tag (used for ECS deployment) |
| `-ci, --auto-approve` | Approve all confirmations |

> If the image tag already exists in ECR, it deploys the existing image. Otherwise, it builds and pushes a new one.

### Step 4: SSL Certificate, Domain Mapping, and HTTPS Listener

1. **Add DNS Records** (from Terraform outputs):

    ```
    CNAME: _1234abcd.uat.example.com → _5678efgh.acm-validations.aws.
    CNAME: alb_hostname → <env>.ws.api.com
    ```

2. **Deploy HTTPS Listener** (after ACM validation is complete):

    ```bash
    ./manage_infra.sh -e <environment> -o deploy -t alb_https_listener
    ```

### Step 5: Verify the Infrastructure

```bash
# Get output values
terraform output

# Verify deployment
curl https://uat.ws.api.com/health   # UAT
curl https://dev.ws.api.com/health   # Dev
curl https://ws.api.com/health       # Prod
```

This should return an `OK` response.

---

## Destroy Steps

### Step 1: Destroy ECS Cluster and ECR Repository

```bash
chmod +x manage_infra.sh
./manage_infra.sh -e <environment> -o destroy -t ecs_cluster
./manage_infra.sh -e <environment> -o destroy -t ecr
```

### Step 2: Destroy Remote Backend

```bash
./manage_backend.sh -e <environment_name> -o destroy
```

### Step 3: Delete SSH Keypair

```bash
./manage_ssh_key_pair.sh -e <environment> -o delete
```

### Step 4: Destroy Cloudwatch Log Group

```bash
./manage_infra.sh -e <environment> -o destroy -t cloudwatch_log_group
```

---

## Frequent Errors

### Terraform State Lock Error

This error occurs when a Terraform command/process is abruptly interrupted:

```
Error: Error acquiring the state lock
Lock Info:
  ID:        50184b6e-737d-0f67-db35-002da3437723
  Operation: OperationTypeApply
```

**Resolution** — ensure no one else is running Terraform, then force-unlock:

```bash
terraform force-unlock <LOCK_ID>
# Example: terraform force-unlock 50184b6e-737d-0f67-db35-002da3437723
```

---

## Troubleshooting

For more information on managing Terraform state:

- [How to Manage Terraform State](https://blog.gruntwork.io/how-to-manage-terraform-state-28f5697e68fa) — Gruntwork
- [Terraform State Locking](https://developer.hashicorp.com/terraform/language/state/locking) — HashiCorp