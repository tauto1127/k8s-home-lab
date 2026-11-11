#!/usr/bin/env bash
set -uo pipefail
# Reset imfile state on CT100 so the new tag starts shipping from now, then verify end-to-end.
echo '=== state files before ==='
pct exec 100 -- ls -la /var/spool/rsyslog/ 2>/dev/null | grep -i nginx || echo none

# Stop rsyslog, clear the stale imfile state, start again
pct exec 100 -- systemctl stop rsyslog
pct exec 100 -- bash -c 'rm -f /var/spool/rsyslog/nginx-access-state'
pct exec 100 -- systemctl start rsyslog
echo 'state_cleared'

sleep 5
# Generate one probe request through the reverse proxy
curl -s -o /dev/null -H "Host: mc.takutk.com" http://192.168.11.15/probe-state-reset
sleep 15

echo '=== CT101 received lines (tail) ==='
pct exec 101 -- tail -2 /var/log/nginx-access.log
echo '=== crowdsec parser metrics ==='
pct exec 101 -- bash -c "cscli metrics 2>/dev/null | sed -n '/Parser Metrics/,/^$/p'"
