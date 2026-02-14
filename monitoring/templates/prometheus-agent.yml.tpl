# Prometheus Agent Configuration for Typesense Monitoring
# This configuration runs Prometheus in agent mode (no local TSDB)
# and forwards all metrics to Amazon Managed Prometheus (AMP)

global:
  scrape_interval: ${scrape_interval}
  external_labels:
    cluster: '${cluster_name}'
    environment: '${environment}'
    service: '${service_name}'

# Remote write configuration for Amazon Managed Prometheus
remote_write:
  - url: ${amp_remote_write_url}
    queue_config:
      capacity: 10000
      max_shards: 50
      min_shards: 1
      max_samples_per_send: 5000
      batch_send_deadline: ${remote_write_interval}
      min_backoff: 30ms
      max_backoff: 5s
    sigv4:
      region: ${aws_region}
    write_relabel_configs:
      # Add environment label to all metrics
      - source_labels: [__name__]
        target_label: environment
        replacement: '${environment}'

# Scrape configuration for Typesense cluster
scrape_configs:
  # Typesense metrics from all cluster nodes via exporter
  - job_name: 'typesense'
    static_configs:
      # In ECS bridge networking, use the linked container hostname (not localhost)
      - targets: ['typesense-exporter:${exporter_port}']
        labels:
          service: 'typesense'
          source: 'typesense_exporter'
          exporter: 'typesense'
          cluster: '${cluster_name}'
    metric_relabel_configs:
      # Drop high-cardinality metrics if needed
      # Uncomment and adjust as needed based on metric volume
      # - source_labels: [__name__]
      #   regex: 'typesense_system_cpu_active_percentage'
      #   action: drop

  # Self-monitoring: Prometheus agent metrics
  - job_name: 'prometheus_agent'
    static_configs:
      - targets: ['localhost:9090']
        labels:
          service: 'prometheus_agent'
          source: 'self'

