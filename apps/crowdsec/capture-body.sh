#!/usr/bin/env bash
set -uo pipefail
# Find the exact body sent. Set debug log and capture the "making HTTP POST" line.
sed -i 's/^log_level: info/log_level: debug/' /etc/crowdsec/notifications/discord.yaml
systemctl restart crowdsec
sleep 4
cscli notifications test discord_default >/dev/null 2>&1
sleep 2
echo '=== exact body sent ==='
grep -a 'making HTTP POST' /var/log/crowdsec.log | tail -1 | sed 's/.*with body //' | cat -A | head -5
