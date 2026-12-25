#!/bin/bash
# t37g.sh - toggle airplane mode, record the radio log, and print the state of other radios
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/37-modem-at; . ../lib.sh
T0=$(sh_user "date '+%m-%d %H:%M:%S.000'" | tr -d '\r')
sh_root "cmd phone radio help 2>&1 | head -3; settings get global airplane_mode_on; cmd connectivity airplane-mode enable; sleep 4; cmd connectivity airplane-mode disable; sleep 10; settings get global airplane_mode_on"
sh_user "logcat -b radio -d -T '$T0'" > $AA_WORK/../tmpF/radioair.txt
sh_root "settings get global bluetooth_on; settings get global wifi_on; dumpsys connectivity | grep 'Active default'; settings get global nfc_on; dumpsys bluetooth_manager | grep -m1 State"
