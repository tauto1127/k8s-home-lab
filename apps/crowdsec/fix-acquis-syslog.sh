#!/usr/bin/env bash
set -euo pipefail
# The forwarded line has a syslog prefix (rsyslog adds timestamp/host/tag) so type should be syslog-wrapped nginx.
# Fix acquis: use type syslog so the nginx parser chain runs after syslog parsing.
cat > /etc/crowdsec/acquis.yaml <<'EOF'
filenames:
  - /var/log/nginx-access.log
labels:
  type: syslog
EOF
systemctl restart crowdsec
sleep 2
cscli explain -f /var/log/nginx-access.log --type syslog 2>&1 | grep -E '🟢|🔴|parse result' | tail -6
