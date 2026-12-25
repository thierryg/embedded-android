#!/bin/bash
# hold the lock of the second device until the file "release" appears (at most 25 minutes)
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB
echo "$1" > $S/e/lock/state-$1
for i in $(seq 1500); do [ -e $S/e/lock/release-$1 ] && break; sleep 1; done
