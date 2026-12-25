#!/bin/bash
# test.sh - plug a virtual cable, configure the port, and follow its network until it is lost.
cd "$(dirname "$0")" && . ../lib.sh
need_device
file=/data/misc/apexdata/com.android.tethering/misc/ethernet/ipconfig.txt
if sh_root "test -e $file && echo present" | grep -q present; then
    echo "SKIP: this device already has an Ethernet configuration"; exit 0
fi
push ethconf
push cable.sh
push bin/ethconf.apk
sh_root "$T/cable.sh plug eth9 10.9.0.1/24"
# the service writes its file only if something changes, and it remembers an earlier run
sh_root "$T/ethconf dhcp eth9; $T/ethconf static eth9 10.9.0.2/24 10.9.0.1"
expect "the port has a static configuration" "eth9: static 10.9.0.2/24" "$(sh_root "$T/ethconf list")"
expect "it is stored in the module's data" "eth9" "$(sh_root "strings $file")"

sh_root "$T/ethconf watch 9 10.9.0.1 7777" >bin/watch.txt &
sleep 5
rules=$(sh_root "ip rule; ip route show table eth9")
sh_root "$T/cable.sh link down"
wait
cat bin/watch.txt
grep eth9 <<<"$rules"
out=$(cat bin/watch.txt)
expect "the request found the network" "available: network [0-9]+" "$out"
expect "it has our address" "link: eth9 .*10.9.0.2/24" "$out"
expect "it is not validated" "internet true, validated false" "$out"
expect "a socket bound to it reaches the server" "says: hello from the other end" "$out"
expect "netd made a routing table for it" "fwmark 0x10[0-9a-f]+/0x1ffff .*lookup eth9" "$rules"
expect "without link, it is lost" "lost: network" "$out"
before=$(sed -n 's/.*requested; the default network is //p' bin/watch.txt)
expect "the default network did not change" "^$before$" \
    "$(sed -n 's/.*ms  the default network is //p' bin/watch.txt)"

sh_root "$T/ethconf dhcp eth9; $T/cable.sh unplug eth9; rm $file"
expect "the port is gone" "does not exist" "$(sh_root "ip link show eth9 2>&1")"
sh_root "rm -f $T/ethconf $T/ethconf.apk $T/cable.sh"
sh_root "rm -f $T/oat/x86_64/ethconf.odex $T/oat/x86_64/ethconf.vdex"
finish
