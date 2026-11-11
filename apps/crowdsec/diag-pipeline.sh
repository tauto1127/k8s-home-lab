#!/usr/bin/env bash
set -uo pipefail
echo '=== CT100 access.log tail ==='
pct exec 100 -- tail -2 /var/log/nginx/access.log
echo '=== CT101 rsyslog filter ==='
pct exec 101 -- grep programname /etc/rsyslog.d/30-nginx-access.conf
echo '=== CT101 rsyslog running? ==='
pct exec 101 -- systemctl is-active rsyslog
echo '=== CT101 udp 514 listening? ==='
pct exec 101 -- ss -uln | grep 514 || echo NOT_LISTENING
