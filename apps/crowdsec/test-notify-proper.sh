#!/usr/bin/env bash
set -uo pipefail
# Properly remove the whitelist parser via cscli (not by editing files), run the scan,
# verify alert + Discord notification, then reinstall the whitelist.

echo '=== STEP 1: remove whitelist parser ==='
cscli parsers remove crowdsecurity/whitelists 2>&1 | tail -2
systemctl restart crowdsec
sleep 5
systemctl is-active crowdsec
echo '=== whitelist gone? ==='
cscli parsers list 2>/dev/null | grep -i whitelist || echo 'no_whitelist_parser'

echo '=== STEP 2: send scan from CT100 (private IP, now NOT whitelisted) ==='
for p in /admin /wp-login.php /phpmyadmin /.env /.git/config /backup.zip /db.sql /shell.php \
         /xmlrpc.php /adminer.php /config.php /actuator/env /server-status /SDK/webLanguage \
         /HNAP1/ /console /manager/html /owa/auth/logon.aspx /remote/login /+CSCOE+/logon.html; do
  curl -s -o /dev/null -H "Host: mc.takutk.com" "http://192.168.11.15$p"
  sleep 0.2
done
echo 'scan_sent'

echo '=== STEP 3: wait for evaluation ==='
sleep 25

echo '=== alerts ==='
cscli alerts list 2>/dev/null | head -8
echo '=== decisions ==='
cscli decisions list 2>/dev/null | head -5
