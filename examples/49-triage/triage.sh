#!/bin/bash
# triage.sh - what happened on this device? A one-page answer from a bugreport or a log.
#
# Usage: triage.sh [FILE]          FILE: bugreport-*.zip, its text, or "logcat -d -b all"
#
# Same output as triage.py: identity of the device, period of each log buffer, crashes, applications
# that did not respond, exceptions of the system, and why processes were killed.
export LC_ALL=C
[ "$1" = -h ] && { sed -n '2,7s/^# \{0,1\}//p' "$0"; exit; }

# The text of a report, from the archive if necessary.
text() {
    if [ -z "$1" ]; then cat
    elif [ "$(head -c 2 "$1")" = PK ]; then unzip -p "$1" "$(unzip -p "$1" main_entry.txt)"
    else cat "$1"; fi
}

tmp=$(mktemp)
trap 'rm "$tmp"' EXIT
text "$1" | awk '
function neutral(s) {
    gsub(/0x[0-9a-f]+/, "0x..", s); gsub(/pid [0-9]+/, "pid N", s); return substr(s, 1, 110)
}
function count(kind, s) { if (!((kind, s) in n)) { names[++total] = s; kinds[total] = kind }; n[kind, s]++ }
function fact(key, value) { if (!(key in facts)) facts[key] = value }
function inside(s) { gsub(/^.*\]: \[|\]$/, "", s); return s }
# Everything after the first "from" fields separated by commas, without the last "drop" ones.
function rest(from, drop,    i, s) {
    for (i = from; i <= nf - drop; i++) s = s (i > from ? "," : "") f[i]
    return s
}
BEGIN { active = 1; last = "?" }
/^------ (SYSTEM|EVENT|RADIO|KERNEL) LOG / { active = !($2 in seen); seen[$2] = 1 }
active && /^--------- beginning of / { buffer = $NF }
/^Build: / { fact("build", substr($0, 8)) }
/^Uptime: up / { s = substr($0, 9); gsub(/ +/, " ", s); fact("uptime", s) }
/^\[ro.boot.bootreason\]: / { fact("boot", inside($0)) }
/^MemTotal: / { fact("total", $2) }
/^MemAvailable: / { fact("available", $2) }
active && /^[0-9][0-9]-[0-9][0-9] [0-9:]+\.[0-9]+ / {
    i = ($4 ~ /^[0-9]+$/ && $5 ~ /^[VDIWEF]$/) ? 3 : 4                  # with or without the user
    if ($i !~ /^[0-9]+$/ || $(i + 2) !~ /^[VDIWEF]$/) next
    pid = $i; tag = $(i + 3); sub(/:$/, "", tag)
    time = substr($0, 1, 14)
    if (buffer != "") { if (!(buffer in first)) { first[buffer] = time; order[++buffers] = buffer }; buffer = "" }
    last = time
    if (tag !~ /^(DEBUG|am_crash|am_anr|am_kill|am_wtf|watchdog)$/) next
    message = $0; sub(/^.* (DEBUG|am_crash|am_anr|am_kill|am_wtf|watchdog) *: /, "", message)
    if (tag == "DEBUG") {
        if (message ~ /^Cmdline: /) { if (!(pid in command)) dead[++deaths] = pid
            command[pid] = substr(message, 10); cause[pid] = "" }
        else if (pid in command && message ~ /^(signal|Abort message:|Cause:) /) {
            sub(/^(signal|Abort message:|Cause:) /, "", message); cause[pid] = message }
        next
    }
    sub(/^\[+/, "", message); sub(/\]+$/, "", message); nf = split(message, f, ",")
    if (tag == "am_crash") count("java", f[3] ": " f[5] ": " neutral(f[6]))
    if (tag == "am_anr") count("anr", f[3] ": " neutral(rest(5, 0)))
    if (tag == "am_wtf") count("wtf", f[3] ": " f[5])
    if (tag == "watchdog") count("watchdog", neutral(message))
    if (tag == "am_kill") {
        s = rest(5, 1); name = f[3]; sub(/:.*/, "", name); out = ""
        while (name != "" && (at = index(s, name))) { out = out substr(s, 1, at - 1) "..."; s = substr(s, at + length(name)) }
        count("kill", neutral(out s))
    }
}
END {
    for (i = 1; i <= deaths; i++) count("native", command[dead[i]] ": " neutral(cause[dead[i]]))
    if ("build" in facts) {
        print "0\tdevice    " facts["build"]
        print "0\tboot      " (facts["boot"] ? facts["boot"] : "?") "; " (facts["uptime"] ? facts["uptime"] : "?")
        printf "0\tmemory    %d MB available of %d\n", int(facts["available"] / 1024), int(facts["total"] / 1024)
    }
    for (i = 1; i <= buffers; i++) print "1\t" first[order[i]] "\t" order[i] "\t" last
    for (i = 1; i <= total; i++) print "2\t" kinds[i] "\t" n[kinds[i], names[i]] "\t" names[i]
}' > "$tmp"

sed -n 's/^0\t//p' "$tmp"
sed -n 's/^1\t//p' "$tmp" | sort -t$'\t' -k1,1 -k2,2 | awk -F'\t' '{ print "period    " $1 " to " $3 "  " $2 }'
for kind in watchdog native java anr wtf kill; do
    awk -F'\t' -v k="$kind" '$1 == 2 && $2 == k { print $3 "\t" $4 }' "$tmp" | sort -t$'\t' -k1,1nr -k2 |
        awk -F'\t' -v k="$kind" 'NR <= 8 { printf "%-8s  %3d x %s\n", NR == 1 ? k : "", $1, $2 }
            END { if (NR > 8) print "          ... and " NR - 8 " others"
                  if (NR == 0) printf "%-8s  none\n", k }'
done
