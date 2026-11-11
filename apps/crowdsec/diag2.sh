#!/usr/bin/env bash
set -uo pipefail
# Probe again and watch CT101 file for the NEW tag ('nginx') lines
curl -s -o /dev/null -H "Host: mc.takutk.com" http://192.168.11.15/probe-newtag
sleep 15
echo '=== latest lines in CT101 ==='
pct exec 101 -- tail -3 /var/log/nginx-access.log
echo '=== crowdsec metrics: parsed lines ==='
pct exec 101 -- bash -c "cscli metrics 2>/dev/null | sed -n '/Acquisition Metrics/,/^$/p'"
