#!/bin/bash
# wifi.sh - enable Wi-Fi, scan, connect to VirtWifi, and print routes and network agents
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/36-ethernet; . ../lib.sh
sh_root 'getprop init.svc.wificond; getprop init.svc.wpa_supplicant; settings get global wifi_on; cmd wifi help | head -5'
sh_user 'cmd wifi set-wifi-enabled enabled'; sleep 4
sh_root 'ps -A -o USER,PID,LABEL,ARGS | grep -iE "[w]ificond|[s]upplicant|[h]ostapd"; service list | grep -iE "wificond|nl80211|supplicant"; cmd wifi start-scan; sleep 3; cmd wifi list-scan-results; cmd wifi status'
sh_user 'cmd wifi connect-network VirtWifi open'; sleep 8
sh_root 'cmd wifi status; ip -br addr show wlan0; ip rule | grep wlan0; dumpsys connectivity | grep -E "Active default|NetworkAgentInfo" | cut -c1-900; dumpsys connectivity | sed -n "/Requests/,+3p" | head -5 | cut -c1-200'
