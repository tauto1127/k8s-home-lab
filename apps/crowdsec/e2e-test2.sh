#!/usr/bin/env bash
set -uo pipefail
# End-to-end: whitelist off -> scan -> check alert AND notification result in log -> restore
echo '=== remove whitelist ==='
cscli parsers remove crowdsecurity/whitelists 2>&1 | tail -1
systemctl restart crowdsec
sleep 5
cscli alerts delete --all 2>&1 | tail -1

echo '=== scan ==='
for p in /admin /wp-login.php /phpmyadmin /.env /.git/config /backup.zip /db.sql /shell.php \
         /xmlrpc.php /adminer.php /config.php /actuator/env /server-status /HNAP1/ \
         /console /manager/html /owa/auth/logon.aspx /remote/login /+CSCOE+/logon.html /cgi-bin/luci; do
  curl -s -o /dev/null -H "Host: mc.takutk.com" "http://192.168.11.15$p"
  sleep 0.2
done
echo 'scan_sent'

echo '=== wait ==='
sleep 30

echo '=== alerts ==='
cscli alerts list 2>/dev/null | head -8
echo '=== notification HTTP result (log) ==='
grep -iE 'non 200|making HTTP POST|got response' /var/log/crowdsec.log 2>/dev/null | tail -5
