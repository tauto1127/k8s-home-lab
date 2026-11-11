#!/usr/bin/env bash
set -uo pipefail
# Strip the rsyslog prefix before writing: use template with just the message body.
cat > /etc/rsyslog.d/30-nginx-access.conf <<'EOF'
module(load="imudp")
input(type="imudp" port="514")
template(name="rawmsg" type="string" string="%msg%\n")
if $programname == 'nginx' then action(type="omfile" file="/var/log/nginx-access.log" template="rawmsg")
& stop
EOF
systemctl restart rsyslog
sleep 3
echo 'rsyslog_reloaded'
