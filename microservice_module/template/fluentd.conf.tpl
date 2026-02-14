<source>
  @type forward
  port 24224
  bind 0.0.0.0
</source>

<match **>
  @type http
  headers {"Authorization": "Bearer ${axiom_token}", "Content-Type": "application/json"}
  json_array true
  endpoint https://${axiom_domain}/v1/datasets/${axiom_dataset}/ingest
  <format>
    @type json
  </format>
  <buffer>
    flush_interval 10s
    chunk_limit_size 5M
    flush_thread_count 2
    retry_max_times 3
  </buffer>
</match>
