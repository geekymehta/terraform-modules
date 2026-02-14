#!/bin/bash

# Install prerequisites
yum install -y gcc make openssl-devel systemd-devel pcre2-devel

# Download and build HAProxy 2.9.0 from source
curl -L "https://www.haproxy.org/download/2.9/src/haproxy-2.9.0.tar.gz" -o haproxy.tar.gz
tar xzf haproxy.tar.gz
cd "haproxy-2.9.0"

make -j$(nproc) \
  TARGET=linux-glibc \
  USE_OPENSSL=1 \
  USE_PCRE2=1 \
  USE_PCRE2_JIT=1 \
  USE_SYSTEMD=1

make install
cd ..

# Install rsyslog separately
yum install -y rsyslog

mkdir -p /etc/haproxy
# Configure HAProxy
cat << EOF_HAPROXY > /etc/haproxy/haproxy.cfg
${haproxy_config_content}
EOF_HAPROXY

# Configure rsyslog for HAProxy
cat << EOF_RSYSLOG > /etc/rsyslog.d/haproxy.conf
${rsyslog_config_content}
EOF_RSYSLOG

# Configure log rotation for HAProxy
cat << EOF_LOGROTATE > /etc/logrotate.d/haproxy
${logrotate_config_content}
EOF_LOGROTATE

# Create systemd service
cat << EOF_SYSTEMD > /usr/lib/systemd/system/haproxy.service
[Unit]
Description=HAProxy Load Balancer
After=network.target

[Service]
EnvironmentFile=-/etc/sysconfig/haproxy
ExecStartPre=/usr/local/sbin/haproxy -f /etc/haproxy/haproxy.cfg -c -q
ExecStart=/usr/local/sbin/haproxy -Ws -f /etc/haproxy/haproxy.cfg -p /run/haproxy.pid $OPTIONS
ExecReload=/bin/kill -USR2 $MAINPID
KillMode=mixed
Restart=always
Type=notify

[Install]
WantedBy=multi-user.target
EOF_SYSTEMD

# Create haproxy user/group
useradd -r haproxy || true

# Setup directories
mkdir -p /var/lib/haproxy /var/log/haproxy
chown -R haproxy:haproxy /var/lib/haproxy /var/log/haproxy

# Start services
systemctl daemon-reload
systemctl enable rsyslog
systemctl restart rsyslog

# Apply sysctl settings
cat << EOF_SYSCTL > /etc/sysctl.d/haproxy.conf
${sysctl_config_content}
EOF_SYSCTL

sysctl --system

# Enable and start HAProxy
systemctl enable haproxy
systemctl start haproxy

# Verify installation
echo "HAProxy version: $(/usr/local/sbin/haproxy -v | head -1)"