#!/usr/bin/env bash
set -uo pipefail
# Fix CT100 filter: programname must match the new Tag="nginx"
pct exec 100 -- bash -c "sed -i \"s/programname == 'nginx-access'/programname == 'nginx'/\" /etc/rsyslog.d/30-crowdsec.conf && cat /etc/rsyslog.d/30-crowdsec.conf"
pct exec 100 -- systemctl restart rsyslog
echo 'restarted'
sleep 5
curl -s -o /dev/null -H "Host: mc.takutk.com" http://192.168.11.15/probe-filter-fixed
sleep 15
echo '=== CT101 tail ==='
pct exec 101 -- tail -2 /var/log/nginx-access.log
echo '=== parser metrics ==='
pct exec 101 -- bash -c "cscli metrics 2>/dev/null | sed -n '/Parser Metrics/,/^$/p'"
echo '=== alerts ==='
pct exec 101 -- bash -c "cscli alerts list 2>/dev/null | head -5"
