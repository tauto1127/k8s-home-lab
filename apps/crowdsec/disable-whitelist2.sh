#!/usr/bin/env bash
set -uo pipefail
# Temporarily neuter the private-IP whitelist by adding a catch-all that never matches
# (safer than deleting: we back up and restore the real file after the test).
WL=/etc/crowdsec/parsers/s02-enrich/whitelists.yaml
cp -a "$WL" /tmp/whitelists.yaml.bak
echo 'backup_done'

# Replace with an empty whitelist (no entries => nothing whitelisted)
cat > "$WL" <<'EOF'
name: crowdsecurity/whitelists
description: "TEMPORARILY DISABLED for notification test"
whitelist:
  reason: "none"
  expression: []
EOF
systemctl restart crowdsec
sleep 4
systemctl is-active crowdsec
echo 'whitelist_disabled'
