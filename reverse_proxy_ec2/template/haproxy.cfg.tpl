global
    log /dev/log local0
    daemon
    maxconn 250000
    tune.bufsize 65536

defaults
    log global
    mode http
    option httplog
    timeout connect 10s
    timeout client  60s
    timeout server  60s

frontend http_in
    bind *:80
    option forwardfor
    default_backend backend_http

frontend https_in
    bind *:443
    option forwardfor
    default_backend backend_https

frontend stats_in
    bind *:${haproxy_stats_port}
    option forwardfor
    default_backend stat

backend backend_http
    http-reuse always
    retries 2 # Number of retries before failing the request
    retry-on all-retryable-errors
    server chat_http_service ${domain_name}:80

backend backend_https
    http-reuse always
    retries 2 # Number of retries before failing the request
    retry-on all-retryable-errors
    fullconn 250000
    server chat_https_service ${domain_name}:443 ssl verify none maxconn 250000

backend stat
    stats enable
    stats uri /my-stats
    stats refresh 10s
    stats show-legends
    stats show-node
    stats auth admin:appname2023