#!/usr/bin/env bash
set -uo pipefail
WH=$(cat /etc/crowdsec/discord-webhook.url)

echo '=== A) embeds format (direct curl) ==='
curl -s -o /dev/null -w 'http=%{http_code}\n' -X POST -H 'Content-Type: application/json' \
  -d '{"embeds":[{"title":"CrowdSec Alert","color":15158332,"fields":[{"name":"Scenario","value":"http-probing","inline":true},{"name":"IP","value":"1.2.3.4","inline":true}]}]}' \
  "$WH"

echo '=== B) simple content (direct curl) ==='
curl -s -o /dev/null -w 'http=%{http_code}\n' -X POST -H 'Content-Type: application/json' \
  -d '{"content":"CrowdSec simple test"}' "$WH"

echo '=== C) what the template renders (simulate) ==='
printf '%s\n' '{"embeds":[{"title":"CrowdSec Alert","color":15158332,"fields":[{"name":"Scenario","value":"test alert","inline":true}]}]}' | jq . >/dev/null 2>&1 && echo 'template_json_valid' || echo 'template_json_INVALID'
