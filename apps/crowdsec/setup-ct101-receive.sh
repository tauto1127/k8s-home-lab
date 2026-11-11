#!/usr/bin/env bash
set -euo pipefail
# Configure CT101 (crowdsec) rsyslog: receive nginx-access from CT100 on UDP 514 into /var/log/nginx-access.log
which rsyslogd >/dev/null 2>&1 || apt-get update -qq && apt-get install -y -qq rsyslog >/dev/null
cat > /etc/rsyslog.d/30-nginx-access.conf <<'EOF'
module(load="imudp")
input(type="imudp" port="514")
if $programname == 'nginx-access' then action(type="omfile" file="/var/log/nginx-access.log")
& stop
EOF
mkdir -p /var/log
touch /var/log/nginx-access.log
rsyslogd -N1 2>&1 | tail -1 || true
systemctl restart rsyslog && echo listen_ok
