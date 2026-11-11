#!/usr/bin/env bash
set -euo pipefail
# CrowdSec acquis for CT101: read the forwarded nginx access log (detection only).
cat > /etc/crowdsec/acquis.yaml <<'EOF'
filenames:
  - /var/log/nginx-access.log
labels:
  type: nginx
EOF
systemctl restart crowdsec
sleep 3
systemctl is-active crowdsec
journalctl -u crowdsec --since '1 min ago' --no-pager 2>/dev/null | grep -iE 'error' | head -5 || echo no_errors
