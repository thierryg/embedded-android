#!/bin/bash
# dd.sh - show the Android part of one kernel file.
# Used by: ch. 45b.
# dd.sh FILE [LINES] [PATTERN] - the Android part of one kernel file (added and removed lines)
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
H=$LAB/w/h; u=$H/up618/linux-6.18.32/$1; [ -f $u ] || u=/dev/null
diff -U1 $u $H/ackdiff/files/$1 | tail -n +3 | grep -E "${3:-.}" | cut -c1-130 | head -${2:-80}
