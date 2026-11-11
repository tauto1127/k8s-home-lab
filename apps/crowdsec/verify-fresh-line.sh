#!/usr/bin/env bash
set -uo pipefail
# Test whether the nginx parser now matches a fresh line with tag 'nginx'.
# Generate a new request through the reverse proxy, wait for rsyslog poll, then check metrics.
curl -s -o /dev/null -H 'Host: mc.takutk.com' http://192.168.11.15/test-crowdsec-probe
sleep 12
echo '=== newest forwarded line ==='
tail -1 /var/log/nginx-access.log
echo '=== parser buckets hit ==='
cscli metrics 2>/dev/null | sed -n '/Parser Dump/,/^$/p' | grep -iE 'nginx' | head -5
echo '=== alerts so far ==='
cscli alerts list -o raw 2>/dev/null | wc -l
