#!/bin/bash
# report.sh - decide whether a report of the CTS, or of another suite of Trade Federation, is
# good.
#
# Usage: report.sh [-w WAIVERS] [-d DAY] [test_result.xml]
#
#   -w WAIVERS  accepted failures, one per line: MODULE CLASS#TEST LAST_DAY REASON
#   -d DAY      the day of the decision, YYYY-MM-DD (default: today)
#
# Same output and same status as report.py.
export LC_ALL=C
waivers=/dev/null day=$(date +%F)
while getopts hw:d: option; do
    case $option in
    w) waivers=$OPTARG ;;
    d) day=$OPTARG ;;
    *) sed -n '2,9s/^# \{0,1\}//p' "$0"; exit 1 ;;
    esac
done
shift $((OPTIND - 1))

# With "<" as the separator of records, each record is one tag and the text that follows it.
awk -v today="$day" -v waivers="$waivers" '
# Return the text without the entities of XML.
function plain(text) {
    gsub(/&lt;/, "<", text); gsub(/&gt;/, ">", text); gsub(/&quot;/, "\"", text)
    gsub(/&apos;/, "\047", text)
    gsub(/&#(10|13|xa|xd);/, "\n", text); gsub(/&#9;/, "\t", text); gsub(/&amp;/, "\\&", text)
    return text
}
# Return an attribute of the tag, or an empty string.
function attribute(name,    start, rest) {
    start = index($0, " " name "=\"")
    if (!start) return ""
    rest = substr($0, start + length(name) + 3)
    return plain(substr(rest, 1, index(rest, "\"") - 1))
}
# Return the first, or the last line of a text.
function first(text) { sub(/\n.*/, "", text); return text }
function last(text) { sub(/[ \t\n]+$/, "", text); sub(/.*\n/, "", text); return text }
# Remember a line of the second part.
function problem(line) { lines[++count] = line; if (line !~ /^waived/) bad++ }
# End of a failed test: is it accepted?
function failed(    key, text) {
    key = module SUBSEP label
    text = message ~ /: Failure$/ ? message ": " last(trace) : message
    if (key in until && until[key] >= today) {
        problem("waived   " module " " label " until " until[key] ": " why[key])
        waived++
        return
    }
    fail++
    if (key in until) problem("EXPIRED  " module " " label " on " until[key] ": " text)
    else problem("FAIL     " module " " label ": " text)
}
BEGIN {
    while ((getline line < waivers) > 0) if (line !~ /^#/ && split(line, part, " ") > 3) {
        until[part[1], part[2]] = part[3]
        sub(/^[^ ]+ +[^ ]+ +[^ ]+ +/, "", line); why[part[1], part[2]] = line
    }
    RS = "<"
}
/^Result / {
    print attribute("suite_name"), attribute("suite_version") ", plan " attribute("suite_plan")
    printf "%-32s %6s %6s %5s %5s %8s\n", "module", "tests", "pass", "fail", "skip", "seconds"
}
/^Module / {
    module = attribute("name"); done = attribute("done"); time = attribute("runtime")
    reason = "no reason given"; n["pass"] = n["fail"] = n["skipped"] = 0
}
/^Reason / { reason = first(attribute("message")) }
/^TestCase / { class = attribute("name") }
/^Test / {
    label = class "#" attribute("name"); result = attribute("result"); message = trace = ""
    if (result != "pass" && result != "fail") result = "skipped"
    n[result]++
    if (result == "pass") pass++
    if (result == "skipped") skipped++
    if (result == "pass" && (module, label) in until)
        problem("USELESS  " module " " label ": it passes, remove the waiver")
}
/^Failure / { message = first(attribute("message")) }
/^StackTrace>/ { trace = plain(substr($0, 12)) }
/^\/Test>/ && result == "fail" { failed() }
/^\/Module>/ {
    printf "%-32s %6d %6d %5d %5d %8.1f\n", module, n["pass"] + n["fail"] + n["skipped"],
        n["pass"], n["fail"], n["skipped"], time / 1000
    if (done != "true") problem("NOT RUN  " module ": " reason)
}
END {
    if (module == "") problem("NOT RUN  no module at all")
    for (i = 1; i <= count; i++) print lines[i]
    printf "%d pass, %d fail, %d waived, %d skipped; ", pass, fail, waived, skipped
    print bad ? bad " problems" : "ready"
    exit bad > 0
}' "${1:-test_result.xml}"
