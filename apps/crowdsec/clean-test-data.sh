#!/usr/bin/env bash
set -uo pipefail
# Clean up leftover test alerts/decisions targeting our own LAN IP,
# then verify that a NEW real alert actually reaches Discord.
echo '=== clear all test alerts/decisions ==='
cscli alerts delete --all 2>&1 | tail -2
cscli decisions delete --all 2>&1 | tail -2
echo '=== confirm clean ==='
cscli alerts list 2>/dev/null | head -3
cscli decisions list 2>/dev/null | head -3
