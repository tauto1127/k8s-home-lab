#!/usr/bin/env bash
set -uo pipefail
echo '=== notifications status ==='
cscli notifications list 2>&1 | grep -E 'discord|Active|----'
echo '=== test plugin delivery ==='
cscli notifications test discord_default 2>&1 | grep -iE 'error|sent|fail' | head -5 || echo no_errors
echo '=== pipeline still healthy? ==='
curl -s -o /dev/null -H "Host: mc.takutk.com" http://192.168.11.15/probe-after-notify
sleep 12
cscli metrics 2>/dev/null | sed -n '/Acquisition Metrics/,/^$/p'
