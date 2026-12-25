#!/bin/bash
# test.sh - compare the content of the maps with the fate of real packets.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/netmaps
gateway=$(sh_user "ip route show table all" | sed -n 's/^default via \([0-9.]*\) .*/\1/p' | head -1)
maps() { sh_root "$T/netmaps $*"; }
uid_of() { sh_user "pm list packages -U $1" | sed -n 's/.*uid:\([0-9]*\).*/\1/p' | head -1; }
# one packet to the gateway with the UID of an application; prints the number of answers
answers() { sh_root "su $1 ping -c 1 -W 1 $gateway 2>&1" | sed -n 's/.* \([0-9]\) received.*/\1/p'; }
allow() { sh_user "cmd connectivity set-background-networking-enabled-for-uid $1 $2" >/dev/null; }
agenda=$(uid_of com.android.calendar)           # has ACCESS_LOCAL_NETWORK
photo=$(uid_of com.android.camera2)             # does not

before=$(maps uids 2000 | awk '$1 == 2000 { print $4 }')
sh_user "ping -c 5 -i 0.2 $gateway" >/dev/null
after=$(maps uids 2000 | awk '$1 == 2000 { print $4 }')
echo "packets sent by the shell: ${before:-0}, then $after"
if [ $((after - ${before:-0})) -ge 5 ]; then ok "the kernel counts the packets of a UID"
else ko "the counter did not move"; fi
expect "the interfaces have their counters" "^lo +[0-9]+ +[0-9]+" "$(maps ifaces)"
expect "the network of the gateway is local" "${gateway%.*}\.[0-9]+/[0-9]+ needs" "$(maps lan)"
expect "the calendar has the permission" "ACCESS_LOCAL_NETWORK" "$(maps perms "$agenda")"
expect "the camera application has not" "uid $photo: none" "$(maps perms "$photo")"

expect "the chain BACKGROUND is active" "active chains:.*BACKGROUND" "$(maps rules "$agenda")"
expect "an application in the background is cut" "^0$" "$(answers "$agenda")"
allow "$agenda" true
allow "$photo" true
expect "the rule of the UID appears" "uid $agenda .*BACKGROUND" "$(maps rules "$agenda")"
expect "allowed, it reaches the gateway" "^1$" "$(answers "$agenda")"
expect "without the permission, the local network is cut" "^0$" "$(answers "$photo")"
allow "$photo" false
sh_user "cmd connectivity set-chain3-enabled true
    cmd connectivity set-package-networking-enabled false com.android.calendar" >/dev/null
expect "the chain OEM_DENY_3 is active" "active chains: OEM_DENY_3" "$(maps rules "$agenda")"
expect "and it cuts the application" "^0$" "$(answers "$agenda")"
sh_user "cmd connectivity set-package-networking-enabled true com.android.calendar
    cmd connectivity set-chain3-enabled false" >/dev/null
allow "$agenda" false
expect "everything is restored" "^active chains: BACKGROUND $agenda$" \
    "$(maps rules "$agenda" | tr '\n' ' ' | sed "s/ $//") $agenda"
sh_user "rm $T/netmaps"
finish
