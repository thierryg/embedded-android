#!/bin/bash
# wifi2.sh - forget the Wi-Fi network, disable Wi-Fi, and check the default network
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/36-ethernet; . ../lib.sh
sh_user 'cmd wifi list-networks; dumpsys connectivity | grep -E "Active default|lingering" | cut -c1-120; dumpsys wifi | grep -iE "nl80211|wificond" | head'
sh_user 'cmd wifi forget-network 0; cmd wifi set-wifi-enabled disabled'; sleep 3
sh_root 'cmd wifi list-networks; cmd wifi status; settings get global wifi_on; dumpsys connectivity | grep "Active default"; ps -A | grep supplicant'
