#!/bin/bash
# guest-memory.sh - count a text in the memory that crosvm gives to a virtual machine.
#
# Usage: guest-memory.sh NAME TEXT        NAME is the name of the machine, for example "vault"
#
# The memory of the guest is a memfd that crosvm maps: root of the host reads it, unless the
# machine is protected. The addresses are computed here: the shell of Android has 32-bit integers.
set -uo pipefail
. "$(cd "$(dirname "$0")" && pwd)/../lib.sh"
pid=$(sh_root "pgrep '^crosvm_$1'") && [ -n "$pid" ] || { echo "no machine $1"; exit 1; }
# [snippet:memory]
sh_root "grep crosvm_guest /proc/$pid/maps" | while read -r range _; do
    first=$((0x${range%-*})) last=$((0x${range#*-}))
    echo "$(((last - first) >> 10)) KB: $(sh_root "dd if=/proc/$pid/mem bs=4096 skip=$((first / 4096)) \
        count=$(((last - first) / 4096)) 2>/dev/null | grep -a -o '$2' | wc -l" < /dev/null) times"
done
# [/snippet]
