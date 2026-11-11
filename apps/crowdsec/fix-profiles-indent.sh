#!/usr/bin/env bash
set -uo pipefail
# Fix profiles.yaml indentation: notifications must be at 1-space indent like filters/decisions.
python3 - <<'PY'
p = '/etc/crowdsec/profiles.yaml'
s = open(p).read()
s = s.replace("\n notifications:\n   - discord_default", "\n notifications:\n   - discord_default")
# correct form: ' notifications:' with single leading space matches ' filters:' style
lines = s.split('\n')
out = []
for ln in lines:
    if ln.strip() == 'notifications:':
        out.append(' notifications:')
    else:
        out.append(ln)
s = '\n'.join(out)
open(p, 'w').write(s)
PY
sed -n '1,14p' /etc/crowdsec/profiles.yaml
python3 -c "import yaml,sys; yaml.safe_load(open('/etc/crowdsec/profiles.yaml')); print('yaml_ok')"
