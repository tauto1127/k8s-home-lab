#!/usr/bin/env bash
set -uo pipefail
echo '=== restore whitelist ==='
cscli parsers install crowdsecurity/whitelists --force 2>&1 | tail -2
systemctl restart crowdsec
sleep 5
systemctl is-active crowdsec
cscli parsers list 2>/dev/null | grep -i whitelist

echo '=== clear test decisions/alerts (they targeted our own LAN IP) ==='
cscli decisions delete --id 2 2>&1 | tail -1
cscli alerts delete --id 1 --id 2 --id 3 2>&1 | tail -1

echo '=== verify pipeline after restore ==='
curl -s -o /dev/null -H "Host: mc.takutk.com" http://192.168.11.15/probe-post-restore
sleep 12
cscli metrics 2>/dev/null | sed -n '/Acquisition Metrics/,/^$/p'
cscli metrics 2>/dev/null | sed -n '/Whitelist Metrics/,/^$/p'
