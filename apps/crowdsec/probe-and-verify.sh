#!/usr/bin/env bash
# Run on host: probe reverse proxy, wait, verify tag+parse+alerts in CT101
curl -s -o /dev/null -H "Host: mc.takutk.com" http://192.168.11.15/probe-cs-tagtest
sleep 15
pct exec 101 -- bash -c 'tail -1 /var/log/nginx-access.log | head -c 130; echo; echo "=== nginx parser bucket ==="; cscli metrics 2>/dev/null | grep -iA3 "nginx-logs" | head -8; echo "=== whitelists/alerts ==="; cscli alerts list 2>/dev/null | head -4'
