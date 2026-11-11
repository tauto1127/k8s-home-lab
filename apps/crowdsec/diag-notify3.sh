#!/usr/bin/env bash
set -uo pipefail
# Check the crowdsec log FILE (not journal) for notification plugin activity
echo '=== crowdsec.log notification lines ==='
grep -iE 'notification|discord|http-plugin' /var/log/crowdsec.log 2>/dev/null | tail -20 || echo 'no log file'
echo
echo '=== log files present ==='
ls -la /var/log/crowdsec* 2>/dev/null
echo
echo '=== profiles.yaml notification wiring ==='
grep -n -A3 'notifications' /etc/crowdsec/profiles.yaml | head -12
