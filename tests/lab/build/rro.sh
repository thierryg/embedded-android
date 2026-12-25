#!/bin/bash
# rro.sh - enable a runtime resource overlay and compare resource values with cmd overlay and idmap2
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/08-products; . ../lib.sh
p=org.example.opal.panel
install_apk bin/panel.apk; install_apk bin/garnet.apk
look() { for r in string/title color/default_led integer/led_count string/server; do echo "$r = $(sh_user "cmd overlay lookup $p $p:$r")"; done; }
sh_user "cmd overlay list $p"; look
sh_user "cmd overlay enable --user 0 $p.garnet"; sleep 1
sh_user "cmd overlay list $p"; look
sh_user "cmd overlay dump $p.garnet"
sh_user "logcat -d -s idmap2:* idmap2d:* OverlayManager:* | tail -10"
sh_root "ls -la /data/resource-cache; idmap2 dump --idmap-path /data/resource-cache/*garnet*idmap"
