#!/usr/bin/env bash
set -uo pipefail
echo '=== 1. notification plugin test (verbose) ==='
cscli notifications test discord_default 2>&1 | tail -20
echo
echo '=== 2. is the plugin binary executable? ==='
ls -la /usr/lib/crowdsec/plugins/notification-http
echo
echo '=== 3. crowdsec log level for notifications ==='
grep -A5 'log_level' /etc/crowdsec/config.yaml | head -10
