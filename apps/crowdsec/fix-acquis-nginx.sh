#!/usr/bin/env bash
set -uo pipefail
# Now that lines are bare nginx format, set acquis type back to nginx.
cat > /etc/crowdsec/acquis.yaml <<'EOF'
filenames:
  - /var/log/nginx-access.log
labels:
  type: nginx
EOF
systemctl restart crowdsec
sleep 5
echo 'crowdsec_restarted'
cscli explain -f /var/log/nginx-access.log --type nginx 2>&1 | grep -E '🟢|🔴|parse' | tail -8
