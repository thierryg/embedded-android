#!/bin/bash
# t33.sh - run the AAudio tone example with low latency, exclusive, capture and power saving options
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/33-aaudio-tone; . ../lib.sh
push bin/tone
for o in "-m low" "-m low -c" "-m none" "-m saving" "-m low -s exclusive" "-m low -b 1"; do echo "== $o"; sh_user "$T/tone $o"; done
