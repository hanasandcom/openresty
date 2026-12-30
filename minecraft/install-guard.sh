#!/bin/sh
set -eu
cd /home/hanasand/openresty
test "$(id -un)" = hanasand
test -r letsencrypt/domeneshop.ini
systemctl is-active --quiet cron
entry='*/5 * * * * /usr/bin/flock -n /home/hanasand/.minecraft-guard.lock /usr/bin/timeout 230 /usr/bin/python3 /home/hanasand/openresty/minecraft/guard.py >/dev/null 2>&1'
current=$(crontab -l)
if ! printf '%s\n' "$current" | grep -Fxq "$entry"; then
    printf '%s\n%s\n' "$current" "$entry" | crontab -
fi
crontab -l | grep -Fx "$entry"
