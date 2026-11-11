#!/usr/bin/env bash
set -uo pipefail
echo '=== acquisition (nginx file now parsed?) ==='
pct exec 101 -- bash -c "cscli metrics 2>/dev/null | sed -n '/Acquisition Metrics/,/^$/p'"
echo '=== parser metrics ==='
pct exec 101 -- bash -c "cscli metrics 2>/dev/null | sed -n '/Parser Metrics/,/^$/p'"
echo '=== buckets (scenario candidates) ==='
pct exec 101 -- bash -c "cscli metrics 2>/dev/null | sed -n '/Bucket Metrics/,/^$/p' | head -20"
echo '=== alerts ==='
pct exec 101 -- bash -c "cscli alerts list 2>/dev/null | head -8"
