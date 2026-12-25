#!/bin/bash
# microdroid.sh - on the second virtual device: an empty Microdroid, then the vault, started twice.
#
# Usage: microdroid.sh        about 2 minutes (not a part of "make check")
#
# The last part looks for the code of the vault from the outside, as root: on the disk, then in
# the memory of crosvm.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
. ../lib.sh
exec 9>"$AA_WORK/cvd2.lock"; flock 9        # one user of the second device at a time
cvd=../cuttlefish/cvd.sh app=org.example.opal.vault
trap '$cvd stop; $cvd start --noresume; $cvd stop' EXIT
# on COMMAND: run it as root on the second device
on() { $cvd sh "$1" 2>&1 | tr -d '\r'; }

$cvd start --noresume || exit 1
./vm-facts.sh

echo "== an empty Microdroid"
# [snippet:empty]
on 'cd /data/local/tmp; vm=/apex/com.android.virt/bin/vm
    start=$(cut -d" " -f1 /proc/uptime)
    timeout 25 $vm run-microdroid --console aa-console --log aa-log 2>&1 |
        while read -r line; do echo "$start $(cut -d" " -f1 /proc/uptime) $line"; done &
    sleep 15; $vm list; ps -AZ -o LABEL,PID,PPID,RSS,ARGS | grep -E "virtmgr|crosvm" | cut -c1-600
    wait'
on 'cat /data/local/tmp/aa-console' > "$AA_WORK/vm-console.txt"
on 'cat /data/local/tmp/aa-log' > "$AA_WORK/vm-log.txt"
# [/snippet]
wc -l "$AA_WORK"/vm-console.txt "$AA_WORK"/vm-log.txt
grep -E "Linux version|Run /init|init first stage|init second stage|Booting|DICE|dice" "$AA_WORK/vm-console.txt" | head -20

# [snippet:vault]
vault() { on "am instrument -w $* $app/.Main"; }
echo "== the vault"
install_apk bin/opalvault.apk
on "pm grant $app android.permission.MANAGE_VIRTUAL_MACHINE"
first=$(vault -e commands "'info;try 1;put CODE-7391;try 1111'"); echo "$first"
second=$(vault -e commands "'info;try 2222;try CODE-7391;try 1;try 2;try 3;try CODE-7391'"); echo "$second"
# [/snippet]
expect "the code is stored" "put CODE-7391 -> stored" "$first"
expect "the wrong try of the first start is counted in the second" "try 2222 -> no, wrong tries: 2" "$second"
expect "the right code resets the counter" "try CODE-7391 -> yes" "$second"
expect "three wrong tries erase it" "try 3 -> no, erased" "$second"
secret() { grep -oE 'secret [0-9a-f]+' <<<"$1"; }
[ -n "$(secret "$first")" ] && [ "$(secret "$first")" = "$(secret "$second")" ] &&
    ok "the secret of the instance is the same after a restart" || ko "$(secret "$first") $(secret "$second")"
expect "another instance has another secret" "secret [0-9a-f]+" \
    "$(vault -e delete 1 -e commands info | grep -v "$(secret "$first")")"

echo "== from the outside, as root"
# [snippet:outside]
vault -e hold 25 -e commands "'put CODE-7391'" > "$AA_WORK/vm-hold.txt" &
sleep 8
on 'dir=$(find /data/user/0/org.example.opal.vault -type d -name vault | head -1); ls -lZ $dir
    echo "code in the files: $(cat $dir/* | grep -a -c CODE-7391)"
    ps -o LABEL,USER,RSS -p $(pgrep "^crosvm_vault")'
./guest-memory.sh vault CODE-7391
# [/snippet]
wait
cat "$AA_WORK/vm-hold.txt"
on 'logcat -d -b all | grep -iE "avc.*(virt|crosvm)" | head -5; cmd package dump org.example.opal.vault | grep -m2 VIRTUAL'
finish
