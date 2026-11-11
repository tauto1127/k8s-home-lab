#!/usr/bin/env bash
set -uo pipefail
# Measure end-to-end latency: timestamp just before curl, then find the line in CT101 and compare.
BEFORE=$(date +%s.%N)
curl -s -o /dev/null -H "Host: mc.takutk.com" "http://192.168.11.15/latency-probe-$(date +%s)"
# Poll CT101 for the line, record when it appears
for i in $(seq 1 60); do
  if pct exec 101 -- grep -q "latency-probe-" /var/log/nginx-access.log 2>/dev/null; then
    AFTER=$(date +%s.%N)
    echo "appeared_after_seconds=$(echo "$AFTER - $BEFORE" | bc)"
    break
  fi
  sleep 0.5
done
