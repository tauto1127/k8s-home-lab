#!/usr/bin/env bash
set -uo pipefail
# Wire discord_default into the profile so alerts actually notify, then test end-to-end.
# 1) Add notification to the default_ip_remediation profile block
cp /etc/crowdsec/profiles.yaml /etc/crowdsec/profiles.yaml.bak.$(date +%s)
python3 - <<'PY'
import re
p = '/etc/crowdsec/profiles.yaml'
s = open(p).read()
# Uncomment / add discord_default under the first profile's notifications list
if 'discord_default' not in s:
    s = s.replace(
        "# notifications:\n#   - slack_default",
        " notifications:\n   - discord_default\n#   - slack_default",
        1)
    open(p, 'w').write(s)
    print('patched')
else:
    print('already_present')
PY
head -25 /etc/crowdsec/profiles.yaml
systemctl restart crowdsec
sleep 4
systemctl is-active crowdsec
