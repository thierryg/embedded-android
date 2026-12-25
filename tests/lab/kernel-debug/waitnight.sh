#!/bin/bash
# wait until the nightly run on the second device is finished
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
L=$LAB/w/h
while pgrep -f 'w/h/night2.sh' >/dev/null; do sleep 5; done
tail -n 30 $L/night2.log | cut -c1-200
