#!/usr/bin/env bash
set -euo pipefail
# Verify CrowdSec parses the real forwarded log (whitelisted dry-run via cscli explain)
echo '=== explain real log file (dry) ==='
cscli explain -f /var/log/nginx-access.log --type nginx 2>&1 | tail -8
echo '=== whitelists & parsers ok? ==='
cscli parsers list -o raw 2>/dev/null | grep -c crowdsecurity || true
