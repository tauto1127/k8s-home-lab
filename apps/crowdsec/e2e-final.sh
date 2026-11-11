#!/usr/bin/env bash
set -uo pipefail
# FINAL e2e: whitelist off -> scan -> real alert should reach Discord -> restore whitelist.
echo '=== clear alerts ==='
cscli alerts delete --all 2>&1 | tail -1
echo '=== whitelist status ==='
cscli parsers list 2>/dev/null | grep -i whitelist || echo 'whitelist_absent'

echo '=== scan ==='
for p in /admin /wp-login.php /phpmyadmin /.env /.git/config /backup.zip /db.sql /shell.php \
         /xmlrpc.php /adminer.php /config.php /actuator/env /server-status /HNAP1/ \
         /console /manager/html /owa/auth/logon.aspx /remote/login /+CSCOE+/logon.html /cgi-bin/luci; do
  curl -s -o /dev/null -H "Host: mc.takutk.com" "http://192.168.11.15$p"
  sleep 0.2
done
echo 'scan_sent'
sleep 30

echo '=== alerts ==='
cscli alerts list 2>/dev/null | head -8
echo '=== notification result (new 400s?) ==='
grep -a -c 'non 200' /var/log/crowdsec.log 2>/dev/null
