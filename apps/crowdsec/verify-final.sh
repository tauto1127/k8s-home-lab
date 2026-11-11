#!/usr/bin/env bash
set -uo pipefail
# Verify: new lines are bare nginx format, and the nginx parser now matches.
curl -s -o /dev/null -H "Host: mc.takutk.com" http://192.168.11.15/probe-template
sleep 15
echo '=== CT101 tail (should be bare nginx format) ==='
pct exec 101 -- tail -2 /var/log/nginx-access.log
echo '=== parser metrics ==='
pct exec 101 -- bash -c "cscli metrics 2>/dev/null | sed -n '/Parser Metrics/,/^$/p'"
echo '=== acquisition metrics ==='
pct exec 101 -- bash -c "cscli metrics 2>/dev/null | sed -n '/Acquisition Metrics/,/^$/p'"
