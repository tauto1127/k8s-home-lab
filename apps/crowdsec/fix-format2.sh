#!/usr/bin/env bash
set -uo pipefail
WH=$(cat /etc/crowdsec/discord-webhook.url)
# Build the Discord payload from a JSON-safe template.
# Strategy: render the alert as JSON via toJson, then wrap it in Discord's {"content": ...}
# using a single-line template (no stray newlines) and escaped quotes.
cat > /etc/crowdsec/notifications/discord.yaml <<EOF
type: http
name: discord_default
log_level: info

group_wait: 10s
group_threshold: 5
max_retry: 3
timeout: 10s

format: |
  {{range . -}}
  {"embeds":[{"title":"CrowdSec Alert","color":15158332,"fields":[{"name":"Scenario","value":"{{.Scenario}}","inline":true},{"name":"Source IP","value":"{{.Source.Value}}","inline":true},{"name":"Events","value":"{{.EventsCount}}","inline":true},{"name":"Started","value":"{{.StartAt}}","inline":false}]}]}
  {{end -}}
url: ${WH}
method: POST
headers:
  Content-Type: application/json
EOF
chmod 600 /etc/crowdsec/notifications/discord.yaml
systemctl restart crowdsec
sleep 4
systemctl is-active crowdsec
echo '=== test ==='
cscli notifications test discord_default 2>&1 | grep -iE 'error|status|response|fail' | head -5
echo '=== log check ==='
grep -iE 'non 200|http' /var/log/crowdsec.log 2>/dev/null | tail -3
