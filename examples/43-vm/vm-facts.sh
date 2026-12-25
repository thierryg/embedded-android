#!/bin/bash
# vm-facts.sh - virtual machines on a device: what the hardware supports, and what runs now.
#
# Usage: vm-facts.sh        read only
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/../lib.sh"
need_device
virt=/apex/com.android.virt
echo "== support"
sh_root "getprop | grep 'ro.boot.hypervisor'; $virt/bin/vm info | grep -vE '^$'"
echo "== Microdroid, in $virt/etc"
sh_root "cd $virt/etc; stat -c '%s %n' fs/* microdroid_initrd_normal.img"
echo "== running machines"
# [snippet:running]
# One crosvm per machine, child of one virtmgr per client. The memory of the guest is in crosvm.
sh_root 'for pid in $(pgrep "^crosvm"); do
    tr "\0" "\n" < /proc/$pid/cmdline > /dev/null || continue
    set -- $(ps -o PPID,RSS,LABEL -p $pid | tail -1)
    echo "$(cat /proc/$pid/comm) pid $pid, $(($2 / 1024)) MB resident, $3"
    echo "  memory of the guest: $(tr "\0" "\n" < /proc/$pid/cmdline | grep -A1 "^--mem$" | tail -1) MB"
    echo "  client: $(ps -o LABEL,NAME -p $(ps -o PPID -p $1 | tail -1) | tail -1)"
done'
# [/snippet]
