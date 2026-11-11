#!/usr/bin/env bash
set -uo pipefail
# Rewrite profiles.yaml cleanly with correct 2-space nesting under the profile item.
cp /etc/crowdsec/profiles.yaml /etc/crowdsec/profiles.yaml.bak.$(date +%s)
cat > /etc/crowdsec/profiles.yaml <<'EOF'
name: default_ip_remediation
#debug: true
filters:
  - Alert.Remediation == true && Alert.GetScope() == "Ip"
decisions:
  - type: ban
    duration: 4h
notifications:
  - discord_default
on_success: break
---
name: default_range_remediation
#debug: true
filters:
  - Alert.Remediation == true && Alert.GetScope() == "Range"
decisions:
  - type: ban
    duration: 4h
on_success: break
EOF
systemctl restart crowdsec
sleep 4
systemctl is-active crowdsec
journalctl -u crowdsec -n 3 --no-pager 2>&1 | tail -3
