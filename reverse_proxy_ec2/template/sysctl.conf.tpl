# Increase the maximum number of allowed open file handles
fs.file-max = 2097152

# Increase the maximum number of PIDs
kernel.pid_max = 65536

# Increase the local port range
net.ipv4.ip_local_port_range = 1024 65535

# Enable TCP Fast Open
net.ipv4.tcp_fastopen = 3

# Increase max backlog
net.core.somaxconn = 131072

# Optimize TCP connections
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 10
net.ipv4.tcp_keepalive_time = 120
net.ipv4.tcp_max_syn_backlog = 131072
net.ipv4.tcp_max_tw_buckets = 400000
net.ipv4.tcp_no_metrics_save = 1
net.core.netdev_max_backlog = 65536

# These settings control the size of TCP buffers, which can impact throughput for connections 
# with high bandwidth-delay products (e.g., long distance connections).
net.core.rmem_max = 16777216
net.core.wmem_max = 16777216
net.ipv4.tcp_rmem = 4096 87380 16777216
net.ipv4.tcp_wmem = 4096 65536 16777216
net.ipv4.tcp_window_scaling = 1

# Disable Source Routing
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.default.accept_source_route = 0

# Reduce ARP Cache Timeout:
net.ipv4.neigh.default.gc_thresh1 = 4096
net.ipv4.neigh.default.gc_thresh2 = 8192
net.ipv4.neigh.default.gc_thresh3 = 16384
net.ipv4.neigh.default.gc_stale_time = 120

# Avoid SYN flood attacks
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_synack_retries = 3

# Disable TCP Timestamps
net.ipv4.tcp_timestamps = 0