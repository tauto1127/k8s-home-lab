#!/usr/bin/env bash
set -uo pipefail
# Temporarily disable the private-IP whitelist so a LAN scan is detected,
# verify Discord notification fires, then restore immediately.

echo '=== backup whitelist config ==='
cp /etc/crowdsec/postoverflows/s01-whitelist/whitelists.yaml /tmp/whitelists.yaml.bak 2>/dev/null || \
  cp /etc/crowdsec/parsers/s02-enrich/whitelists.yaml /tmp/whitelists.yaml.bak 2>/dev/null || \
  echo 'whitelist file not found in usual paths'

echo '=== locate whitelist file ==='
find /etc/crowdsec -name 'whitelists.yaml' 2>/dev/null

echo '=== disable via cscli ==='
cscli collections disable crowdsecurity/whitelists 2>&1 | tail -2
systemctl restart crowdsec
sleep 4
systemctl is-active crowdsec
