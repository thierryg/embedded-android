#!/bin/bash
# checkall.sh - run "make check" in the examples of chapters 45 to 50.
# Used by: all these examples.
# run "make check" in all the examples of chapters 45 to 50, one after the other
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples || exit 1
for d in 45-gki-module 45-kernel-config 45b-android-kernel 46-char-driver 47-filesystems 48-bringup \
         49-crash 49-debugger 49-triage 50-perfetto 50-flame; do
    s=$(date +%s); echo "=== $d"
    (cd $d && timeout 400 make check 2>&1 | grep -aE '^(FAIL|SKIP|not ok)|passed|rror:' | tail -8)
    echo "    $(($(date +%s)-s)) s"
done
echo finished
