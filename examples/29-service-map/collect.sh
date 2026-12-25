#!/bin/bash
# collect.sh - the services of a device: one line NAME|INTERFACE|PROCESS|SELINUX TYPE for each.
#
# Usage: collect.sh > device.map        (CVD_NUM=2 for the second virtual device; about 20 s)
#
# servicemanager gives the names, the Binder driver the process ("dumpsys --pid"), and the files
# service_contexts of the partitions the type. Root is needed to read /proc of the other users.
cd "$(dirname "$0")" && . ../lib.sh
# [snippet:collect]
sh_root '
cat /*/etc/selinux/*service_contexts | grep "^[a-zA-Z]" > /data/local/tmp/contexts.$$
service list | tail -n +2 | while read -r number rest; do
    name=${rest%%: \[*}; interface=${rest##*: \[}
    pid=$(dumpsys --pid "$name" 2>/dev/null </dev/null | tail -1)
    case $pid in
        ""|*[!0-9]*) process=unknown ;;    # the service left, or does not answer
        *) process=$(tr "\0" "\n" </proc/$pid/cmdline | head -1) ;;
    esac
    type=$(grep -F -m1 "$name " /data/local/tmp/contexts.$$ | grep -o "object_r:[^:]*")
    echo "$name|${interface%]}|$process|${type#object_r:}"
done
rm -f /data/local/tmp/contexts.$$'
# [/snippet]
