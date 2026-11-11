#!/usr/bin/env bash
set -uo pipefail
# Simulate a real attack pattern (path scan) against the reverse proxy so CrowdSec
# builds a bucket and fires an alert -> Discord notification.
# Safe: only HTTP GETs to non-existent paths; no exploit payloads.
TARGET="http://192.168.11.15"
HOSTHDR="mc.takutk.com"

echo '=== baseline alerts ==='
cscli alerts list 2>/dev/null | head -3

echo '=== sending 25 requests to sensitive paths (simulated scan) ==='
for p in /admin /wp-login.php /phpmyadmin /config.php /.env /.git/config /backup.zip /db.sql \
         /adminer.php /xmlrpc.php /shell.php /cgi-bin/luci /actuator/env /server-status \
         /SDK/webLanguage /HNAP1/ /login.action /console /manager/html /solr/admin \
         /vendor/phpunit/phpunit/src/Util/PHP/eval-stdin.php /owa/auth/logon.aspx \
         /autodiscover/autodiscover.xml /remote/login /+CSCOE+/logon.html; do
  curl -s -o /dev/null -H "Host: $HOSTHDR" "$TARGET$p"
  sleep 0.3
done
echo 'scan_sent'

echo '=== waiting for crowdsec to evaluate ==='
sleep 20

echo '=== alerts now ==='
cscli alerts list 2>/dev/null | head -10
echo '=== decisions ==='
cscli decisions list 2>/dev/null | head -5
