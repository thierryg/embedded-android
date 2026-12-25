#!/bin/bash
# test.sh - start the four services, look at their parents, and compare their memory.
cd "$(dirname "$0")" && . ../lib.sh
need_device
expect "installation" "Success" "$(install_apk bin/species.apk)"
sh_user "rm -f $T/species.apk"
out=$(mktemp)
sh_user "am instrument -w org.example.species/.Report" >"$out" &
sleep 4 # the instrumentation keeps the services alive for three seconds
list=$(sh_root 'ps -A -o USER,PID,PPID,RSS,LABEL,NAME | grep -E "^USER|zygote|species"')
wait
echo "$list"
cat "$out"
# field SERVICE NUMBER: a field of the report
field() { awk -v s="$1" -v n="$2" '$1 == s { print $n }' "$out"; }
# parent SERVICE: the name of the parent of the process of a service
parent() { awk -v p="$(field "$1" 3)" '$2 == p { print $NF }' <<<"$list"; }
expect "Managed comes from the zygote" "^zygote64$" "$(parent Managed)"
expect "ManagedPreloaded comes from the zygote of the application" "^org.example.species_zygote$" \
    "$(parent ManagedPreloaded)"
expect "Native comes from zygote_next" "^zygote_next$" "$(parent Native)"
expect "NativePreloaded comes from the native zygote of the application" \
    "^org.example.species_zygote_native$" "$(parent NativePreloaded)"
for s in ManagedPreloaded NativePreloaded; do
    [ "$(field $s 6)" = "$(field $s 3)" ] && ok "$s inherits the preload" || ko "$s: $(field $s 6)"
done
[ $(($(field Native 5) * 3)) -lt "$(field Managed 5)" ] && ok "a native service is much smaller" ||
    ko "memory: $(field Native 5) $(field Managed 5)"
expect "uninstallation" "Success" "$(sh_user pm uninstall org.example.species)"
# On the tested version the native zygote of the application survives the uninstallation.
sh_root 'pkill -f ^org.example.species_zygote_native'
rm -f "$out"
finish
