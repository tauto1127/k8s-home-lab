#!/usr/bin/env bash
set -uo pipefail
# Measure rsyslog imfile latency and resource overhead on CT100 + CT101.
echo '=== CT100 rsyslog resource usage ==='
pct exec 100 -- bash -c "systemctl show rsyslog -p MainPID --value | xargs -r ps -o pid,%cpu,%mem,rss,etime,cmd -p"
echo '=== CT101 rsyslog resource usage ==='
pct exec 101 -- bash -c "systemctl show rsyslog -p MainPID --value | xargs -r ps -o pid,%cpu,%mem,rss,etime,cmd -p"
echo '=== CT101 crowdsec resource usage ==='
pct exec 101 -- bash -c "systemctl show crowdsec -p MainPID --value | xargs -r ps -o pid,%cpu,%mem,rss,etime,cmd -p"
echo '=== CT101 total memory ==='
pct exec 101 -- free -m | head -2
echo '=== imfile poll interval config ==='
pct exec 100 -- bash -c "grep -rE 'pollinterval|PollInterval' /etc/rsyslog.conf /etc/rsyslog.d/ 2>/dev/null || echo default_not_set"
