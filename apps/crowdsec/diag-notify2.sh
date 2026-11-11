#!/usr/bin/env bash
set -uo pipefail
# Enable debug logging for the notification plugin, then test.
cp /etc/crowdsec/notifications/discord.yaml /tmp/discord.yaml.bak
sed -i 's/^log_level: info/log_level: debug/' /etc/crowdsec/notifications/discord.yaml
grep log_level /etc/crowdsec/notifications/discord.yaml

echo '=== test with debug ==='
cscli notifications test discord_default 2>&1 | grep -iE 'http|error|status|url|response|fail' | head -15
