#!/usr/bin/env bash
set -uo pipefail
# Full end-to-end test: remove whitelist -> scan -> verify alert -> Discord -> restore.

echo '=== STEP 1: remove whitelist parser ==='
cscli parsers remove crowdsecurity/whitelists 2>&1 | tail -1
systemctl restart crowdsec
sleep 5
systemctl is-active crowdsec

echo '=== STEP 2: clear old alerts ==='
cscli alerts delete --all 2>&1 | tail -1

echo '=== STEP 3: scan (20 sensitive paths) ==='
for p in /admin /wp-login.php /phpmyadmin /.env /.git/config /backup.zip /db.sql /shell.php \
         /xmlrpc.php /adminer.php /config.php /actuator/env /server-status /HNAP1/ \
         /console /manager/html /owa/auth/logon.aspx /remote/login /+CSCOE+/logon.html /cgi-bin/luci; do
  curl -s -o /dev/null -H "Host: mc.takutk.com" "http://192.168.11.15$p"
  sleep 0.2
done
echo 'scan_sent'

echo '=== STEP 4: wait for detection + notification ==='
sleep 30

echo '=== alerts ==='
cscli alerts list 2>/dev/null | head -8
echo '=== decisions ==='
cscli decisions list 2>/dev/null | head -5
