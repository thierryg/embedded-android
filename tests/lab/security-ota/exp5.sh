#!/bin/bash
# exp5.sh - second runs of the experiments named in exp5.list, on the second device
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
D=$LAB/w/g44
for x in $(cat $D/tool/exp5.list); do bash "$D/tool/exp4-$x.sh" > "$D/exp5-$x.log" 2>&1; done
exit 0
