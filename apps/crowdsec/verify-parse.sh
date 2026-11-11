#!/usr/bin/env bash
set -euo pipefail
# Verify CrowdSec parsing in CT101: metrics + synthetic malicious-line explain
echo '=== alerts count ==='
cscli alerts list -o raw 2>/dev/null | wc -l || true
echo '=== acquisition metrics ==='
cscli metrics 2>/dev/null | sed -n '/Acquisition Metrics/,/^$/p' | head -8
echo '=== explain synthetic Hikvision scan line ==='
echo '5.187.38.30 - - [11/Nov/2026:07:00:00 +0900] "GET /SDK/webLanguage HTTP/1.1" 404 196 "-" "Mozilla/5.0"' | cscli explain --type nginx 2>&1 | tail -10
