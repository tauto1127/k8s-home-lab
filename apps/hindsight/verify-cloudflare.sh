#!/usr/bin/env bash
# Non-secret, fail-closed public connectivity checks for Hindsight's OAuth Worker.
set -euo pipefail
worker="https://hindsight.takutk.com"
origin="https://hindsight-origin.takutk.com"
status() {
  curl --silent --show-error --connect-timeout 5 --max-time 15     --output /dev/null --write-out '%{http_code}' "$1"
}
if [[ "$(status "$origin/health")" != "403" ]]; then
  echo "ERROR: private origin is not WAF-blocked for anonymous clients." >&2
  exit 2
fi
echo "PASS: origin denies unauthenticated requests (403)"
if [[ "$(status "$worker/health")" != "200" ]]; then
  echo "ERROR: OAuth Worker health endpoint is not ready." >&2
  exit 3
fi
echo "PASS: OAuth Worker health endpoint (200)"
metadata="$(curl --silent --show-error --connect-timeout 5 --max-time 15   "$worker/.well-known/oauth-authorization-server")"
if ! printf '%s' "$metadata" | python3 -c \
 'import json,sys;x=json.load(sys.stdin); assert x.get("authorization_endpoint");assert x.get("token_endpoint");print("PASS: OAuth discovery endpoints published")'; then
  echo "ERROR: invalid OAuth metadata" >&2
  exit 4
fi
code="$(curl --silent --show-error --connect-timeout 5 --max-time 15 \
  --output /dev/null --write-out '%{http_code}' \
  -X POST "$worker/mcp" -H 'Content-Type: application/json' \
  --data '{"jsonrpc":"2.0","id":1,"method":"tools/list"}')"
if [[ "$code" != "401" && "$code" != "403" ]]; then
  echo "ERROR: unauthenticated MCP returned HTTP $code, expected 401 or 403" >&2
  exit 5
fi
echo "PASS: unauthenticated MCP rejected ($code)"
