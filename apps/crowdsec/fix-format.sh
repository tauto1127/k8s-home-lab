#!/usr/bin/env bash
set -uo pipefail
# Fix: remove trailing newline from the format template (Discord rejects malformed JSON).
WH=$(cat /etc/crowdsec/discord-webhook.url)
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
  {"content": "🚨 **CrowdSec Alert**\\n**Scenario:** {{.Scenario}}\\n**Source IP:** {{.Source.Value}}\\n**Country:** {{.Source.Cn}}{{if .Source.AsNumber}} (AS{{.Source.AsNumber}}){{end}}\\n**Events:** {{.EventsCount}}\\n**Started:** {{.StartAt}}"}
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
cscli notifications test discord_default 2>&1 | grep -iE 'error|response|fail' | head -5
