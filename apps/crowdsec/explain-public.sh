#!/usr/bin/env bash
set -uo pipefail
# Verify scenario fires for a scan-like line WITHOUT touching whitelist:
# use cscli explain with a public source IP to see if a scenario would trigger.
echo '=== explain with PUBLIC source IP (simulated attacker 45.148.10.99) ==='
cscli explain --type nginx -f /dev/stdin <<'EOF' 2>&1 | grep -E '🟢|🔴|scenario|bucket' | tail -12
45.148.10.99 - - [11/Nov/2026:09:45:00 +0900] "GET /wp-login.php HTTP/1.1" 404 162 "-" "Mozilla/5.0"
EOF
