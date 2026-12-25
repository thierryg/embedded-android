#!/bin/bash
# startup.sh - explain the first application start of a Perfetto trace.
#
# Usage: startup.sh TRACE
#
# Same output as startup.py. The questions are in startup.sql; trace_processor answers them.
# TRACE_PROCESSOR gives the path of trace_processor_shell (default: the one of get-tools.sh).
export LC_ALL=C
[ $# = 1 ] || { sed -n '2,7s/^# \{0,1\}//p' "$0"; exit 1; }
tool=${TRACE_PROCESSOR:-${AA_WORK:-$HOME/android-lab}/tools/perfetto/trace_processor_shell}

"$tool" query --quiet --format csv -f "$(dirname "$0")/startup.sql" "$1" | awk '
# Split a line of CSV into f[1..n]; the values contain no quote.
function split_csv(line,    n) {
    n = 0
    while (length(line)) {
        if (substr(line, 1, 1) == "\"") { line = substr(line, 2); e = index(line, "\""); f[++n] = substr(line, 1, e - 1); line = substr(line, e + 2) }
        else { e = index(line, ","); if (!e) e = length(line) + 1; f[++n] = substr(line, 1, e - 1); line = substr(line, e + 1) }
    }
    return n
}
BEGIN {
    count = split("state section wait binder", kinds, " ")
    title["state"] = "State of the main thread"; title["section"] = "Sections of the application"
    title["wait"] = "Longest waits"; title["binder"] = "Binder calls of the main thread"
}
NF == 0 || /^"kind"/ { next }
{
    split_csv($0)
    if (f[1] == "start") { total = f[5]; head = f[2] ": " f[3] " start, " sprintf("%.1f", f[5]) " ms"; next }
    n = split(f[2], part, "::")
    name = n > 1 ? part[n - 1] "::" part[n] : f[2]
    sub(/^.*\./, "", name)
    text = name (f[3] == "" ? "" : " " f[3])
    out[f[1]] = out[f[1]] sprintf("  %7.1f ms %3.0f%% %4d x  %s\n", f[5], 100 * f[5] / total, f[4], text)
}
END {
    if (head == "") { print "startup: no application start in this trace" > "/dev/stderr"; exit 1 }
    print head
    for (i = 1; i <= count; i++) printf "%s:\n%s", title[kinds[i]], out[kinds[i]]
}'
