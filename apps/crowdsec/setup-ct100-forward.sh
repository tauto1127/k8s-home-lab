#!/usr/bin/env bash
set -euo pipefail
# Configure CT100 (ReverseProxy) rsyslog: forward nginx access.log to CT101 UDP 514.
# Runs ON the Proxmox host; executes inside CT100 via pct exec, using stdin to avoid quoting issues.
pct exec 100 -- bash -s <<'INNER'
cat > /etc/rsyslog.d/30-crowdsec.conf <<'EOF'
# CrowdSec: forward nginx access log to crowdsec LXC (192.168.11.154)
module(load="imfile")
input(type="imfile" File="/var/log/nginx/access.log" Tag="nginx-access" StateFile="nginx-access-state")
if $programname == 'nginx-access' then action(type="omfwd" target="192.168.11.154" port="514" protocol="udp")
& stop
EOF
rsyslogd -N1 2>&1 | tail -1
systemctl restart rsyslog && echo forward_ok
INNER
