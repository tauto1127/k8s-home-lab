#!/usr/bin/env bash
set -uo pipefail
# Configure CrowdSec Discord notification via http plugin (no AI path).
# Webhook URL is read from a root-only file so it never lands in config history/logs.
WH_FILE=/etc/crowdsec/discord-webhook.url
if [ ! -s "$WH_FILE" ]; then
  echo "missing $WH_FILE"
  exit 1
fi
WH=$(cat "$WH_FILE")

cat > /etc/crowdsec/notifications/discord.yaml <<EOF
type: http
name: discord_default
log_level: info

group_wait: 10s
group_threshold: 5
max_retry: 3
timeout: 10s

# Discord webhook expects {"content": "..."} — build a readable message per alert
format: |
  {{range . -}}
  {"content": "🚨 **CrowdSec Alert**\\n**Scenario:** {{.Scenario}}\\n**Source IP:** {{.Source.Value}}\\n**Country:** {{.Source.Cn}}{{if .Source.AsNumber}} (AS{{.Source.AsNumber}}){{end}}\\n**Events:** {{.EventsCount}}\\n**Started:** {{.StartAt}}\\n**Decision:** {{.Scenario}}"}
  {{end -}}

url: ${WH}
method: POST
headers:
  Content-Type: application/json
EOF
chmod 600 /etc/crowdsec/notifications/discord.yaml

# Enable the notification globally
cscli notifications enable discord_default 2>&1 | tail -2
systemctl restart crowdsec
sleep 4
systemctl is-active crowdsec
cscli notifications list 2>&1 | head -12
