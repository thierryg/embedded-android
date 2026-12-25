#!/bin/bash
# hals.sh - which process implements which HAL of the device, and where it is installed.
#
# Usage: hals.sh [PATTERN]        (example: hals.sh light)
#
# The list comes from servicemanager, the process from "dumpsys --pid", which asks the driver,
# and the user and the SELinux domain from "ps".
set -u
cd "$(dirname "$0")"
pattern=${1:-.}
../cuttlefish/cvd.sh sh '
for name in $(service list | sed -n "s/^[0-9]*.\([a-z.0-9]*[.]I[A-Z][^:]*\): .*/\1/p" |
        grep -E "^(android[.]hardware|vendor[.])"); do
    pid=$(dumpsys --pid $name 2>/dev/null | head -1)
    [ -d /proc/$pid ] && echo "$name $pid $(readlink /proc/$pid/exe) $(ps -o USER= -p $pid) $(
        tr -d "\0" </proc/$pid/attr/current)"
done' </dev/null | grep -E "$pattern" | sort -k3,3 -k1,1 | awk '
    $3 != last { split($5, context, ":"); printf "%s (pid %s, %s, %s)\n", $3, $2, $4, context[3] }
    { last = $3; print "    " $1; n++ }
    END { print n " instances" }'
