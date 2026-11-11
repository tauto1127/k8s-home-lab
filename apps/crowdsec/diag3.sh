#!/usr/bin/env bash
set -uo pipefail
# Diagnose why CT100's imfile is not shipping after the tag change.
echo '=== CT100 rsyslog config ==='
pct exec 100 -- cat /etc/rsyslog.d/30-crowdsec.conf
echo '=== CT100 rsyslog status ==='
pct exec 100 -- systemctl is-active rsyslog
echo '=== CT100 imfile module loaded? ==='
pct exec 100 -- bash -c 'rsyslogd -N1 2>&1 | grep -i imfile || echo no_imfile_mention'
echo '=== CT100 can reach CT101:514? ==='
pct exec 100 -- bash -c 'logger -n 192.168.11.154 -P 514 -d --tag nginx "TESTDIRECT nginx line"; echo sent'
sleep 3
echo '=== CT101 file tail ==='
pct exec 101 -- tail -2 /var/log/nginx-access.log
