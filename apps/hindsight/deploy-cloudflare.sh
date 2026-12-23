#!/usr/bin/env bash
# Publish only after the private origin is protected by the Cloudflare WAF.
set -euo pipefail
cd "$(dirname "$0")/oauth-proxy"

if grep -q 'REPLACE_WITH_' wrangler.toml; then
  echo "Cloudflare KV namespace ID is not configured in wrangler.toml." >&2
  exit 2
fi

origin="https://hindsight-origin.takutk.com"
status="$(curl -sS -L --max-redirs 0 --connect-timeout 8 --max-time 15 \
   -o /dev/null -w '%{http_code}' "$origin/health" || true)"

if [[ "$status" != "403" ]]; then
  echo "Refusing to publish: unauthenticated origin returned HTTP $status instead of WAF 403." >&2
  echo "Check Cloudflare Tunnel DNS, WAF rule, and X-Proxy-Secret protection." >&2
  exit 3
fi

echo "Origin WAF unauthenticated check passed."
echo "Ensure Worker secrets SESSION_SECRET, PROXY_SECRET,"
echo "HINDSIGHT_API_TOKEN, and ALLOWED_EMAIL are set in Cloudflare."
npx wrangler deploy
