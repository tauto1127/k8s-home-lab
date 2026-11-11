#!/usr/bin/env bash
set -uo pipefail
# Run ON THE PROXMOX HOST. Fix rsyslog tag on CT100, filter on CT101, restart both, verify parse.
pct exec 100 -- bash -c "sed -i 's/Tag=\"nginx-access\"/Tag=\"nginx\"/' /etc/rsyslog.d/30-crowdsec.conf && systemctl restart rsyslog && echo ct100_tag_fixed"
pct exec 101 -- bash -c "sed -i \"s/programname == 'nginx-access'/programname == 'nginx'/\" /etc/rsyslog.d/30-nginx-access.conf && systemctl restart rsyslog && echo ct101_filter_fixed"
pct exec 101 -- bash -c "systemctl restart crowdsec && echo crowdsec_restarted"
sleep 8
pct exec 101 -- bash -c "cscli explain -f /var/log/nginx-access.log --type syslog 2>&1 | grep -E '🟢|parser' | tail -5"
