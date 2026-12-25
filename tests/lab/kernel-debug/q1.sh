#!/bin/bash
# q1.sh - print the kernel source of android_rvh_probe_register with its surrounding comments
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/h/common
f=$(grep -rl "int android_rvh_probe_register" --include=*.c . | head -2); echo "$f"
for x in $f; do grep -n "android_rvh_probe_register" -B45 -A32 $x | cut -c1-110 | head -110; done
