#!/usr/bin/env bash
set -uo pipefail
# Restore whitelist and clean test alerts/decisions.
echo '=== restore whitelist ==='
cscli parsers install crowdsecurity/whitelists --force 2>&1 | tail -1
systemctl restart crowdsec
sleep 5
systemctl is-active crowdsec
cscli parsers list 2>/dev/null | grep -i whitelist

echo '=== clear test alerts/decisions ==='
cscli alerts delete --all 2>&1 | tail -1
cscli decisions delete --all 2>&1 | tail -1

echo '=== verify clean ==='
cscli alerts list 2>/dev/null | head -3
cscli decisions list 2>/dev/null | head -3

echo '=== pipeline sanity ==='
curl -s -o /dev/null -H "Host: mc.takutk.com" http://192.168.11.15/probe-final
sleep 12
cscli metrics 2>/dev/null | sed -n '/Acquisition Metrics/,/^$/p'
