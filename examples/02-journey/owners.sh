#!/bin/bash
# owners.sh - which partition owns the programs that run on an Android device (see owners.py).
#
# Usage: owners.sh [-l] FILE        FILE is the output of snapshot.sh; -l lists the programs
set -euo pipefail
export LC_ALL=C
listing=0
[ "$1" = -l ] && { listing=1; shift; }

# Two passes over the file: the first one reads the modules, the second one the processes.
awk -v listing=$listing '
# field(name): the value of an XML attribute of the current line.
function field(name,   s) {
    s = $0
    sub(".* " name "=\"", "", s)
    sub("\".*", "", s)
    return s
}
# add(part): count the current process in one line of the table.
function add(part) {
    count[part]++
    if (!((part, $5) in seen)) { seen[part, $5]; programs[part]++; if (apex) modular[part]++ }
    if (!((part, domain) in known)) { known[part, domain]; domains[part]++ }
}
/^<apex-info / {
    if (NR == FNR) { split(field("preinstalledModulePath"), p, "/"); modules[field("moduleName")] = p[2] }
    next
}
NR == FNR { next }
{
    split($5, p, "/"); part = p[2]; apex = part == "apex"
    if (apex) part = p[3] in modules ? modules[p[3]] : "?"
    split($4, c, ":"); domain = c[3]
    if (listing) { each[sprintf("%-10s|%s", part, $5)]++; next }
    add(part); add("all")
}
END {
    for (e in each) { split(e, p, "|"); printf "%s %3d %s\n", p[1], each[e], p[2] }
    for (part in count)
        printf "%s %-10s %8d %8d %9d %8d\n", part == "all" ? 2 : 1, part, programs[part], modular[part], count[part], domains[part]
}' "$1" "$1" |
if [ $listing = 1 ]; then
    sort -k1,1 -k3
else
    printf '%-10s %8s %8s %9s %8s\n' partition programs "in APEX" processes domains
    sort | cut -c3-
fi
