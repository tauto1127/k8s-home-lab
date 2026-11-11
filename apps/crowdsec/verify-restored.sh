#!/usr/bin/env bash
set -uo pipefail
echo '=== crowdsec active? ==='
systemctl is-active crowdsec
echo '=== whitelist restored? ==='
head -3 /etc/crowdsec/parsers/s02-enrich/whitelists.yaml
echo '=== pipeline check ==='
curl -s -o /dev/null -H "Host: mc.takutk.com" http://192.168.11.15/probe-restored
sleep 12
cscli metrics 2>/dev/null | sed -n '/Acquisition Metrics/,/^$/p'
echo '=== whitelist metrics ==='
cscli metrics 2>/dev/null | sed -n '/Whitelist Metrics/,/^$/p'
