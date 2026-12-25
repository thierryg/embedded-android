#!/system/bin/sh
# map.sh - map each system service to its interface and to the process that hosts it
service list | tail -n +2 | while read -r n rest; do name=${rest%%: \[*}; i=${rest##*: \[}; p=$(dumpsys --pid "$name" 2>/dev/null </dev/null | tail -1); case $p in *[!0-9]*|"") pn="-" ;; *) pn=$(tr "\0" "\n" < /proc/$p/cmdline | head -1);; esac; echo "$name|${i%]}|$pn"; done
