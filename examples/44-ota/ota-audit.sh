#!/bin/bash
# ota-audit.sh - is everything that an update needs enabled?
#
# Usage: ota-audit.sh device             examine the running device (userdebug: it needs root)
#        ota-audit.sh facts FILE         the same, with the saved output of ota-facts.sh
#        ota-audit.sh product DIRECTORY  examine the makefiles and fstab files of a product
#
# The rules are in ota-audit.rules. The exit status is 1 if something is missing.
# ota-audit.py is the same program in Python.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib.sh"

# rules KIND: its rules, one per line, with tabs between the fields
rules() { grep "^$1 | " "$here/ota-audit.rules" | sed 's/ | /\t/g'; }

count_ok=0 count_warning=0 count_missing=0
# result STATUS GROUP WHAT VALUE CAUSE: print one line, and the cause of a problem
result() {
    printf '%-8s %-9s %s%s\n' "$1" "$2" "$3" "${4:+: $4}"
    case $1 in
    OK) count_ok=$((count_ok + 1)); return ;;
    WARNING) count_warning=$((count_warning + 1)) ;;
    *) count_missing=$((count_missing + 1)) ;;
    esac
    printf '%-18s -> %s\n' "" "$5"
}
# summary: the last line, and the exit status
summary() {
    echo "$count_ok ok, $count_warning warnings, $count_missing missing"
    [ $count_missing = 0 ]
}

# audit_device FACTS
audit_device() {
    local level group fact pattern what cause value
    [ -n "$1" ] || { echo "ota-audit: no answer from the device" >&2; exit 1; }
    while IFS=$'\t' read -r _ level group fact pattern what cause; do
        value=$(sed -n "s/^$fact=//p" <<<"$1" | head -1 | sed 's/^ *//; s/ *$//')
        [[ $value =~ $pattern ]] && level=OK
        result "$level" "$group" "$what" "$value" "$cause"
    done < <(rules device)
    summary
}

# audit_product DIRECTORY
audit_product() {
    local text level group pattern what cause
    text=$(find "$1" -type f \( -name '*.mk' -o -name 'fstab*' \) | sort |
        while read -r file; do cat "$file"; echo; done | grep -vE '^[[:space:]]*#' || true)
    [ -n "$text" ] || { echo "ota-audit: no makefile in $1" >&2; exit 1; }
    while IFS=$'\t' read -r _ level group _ pattern what cause; do
        grep -qE -- "$pattern" <<<"$text" && level=OK
        result "$level" "$group" "$what" "" "$cause"
    done < <(rules product)
    summary
}

case "${1:-}:$#" in
device:1)
    push "$here/ota-facts.sh" aa-ota-facts
    audit_device "$(sh_root "sh $T/aa-ota-facts 2>/dev/null; rm $T/aa-ota-facts")" ;;
facts:2) audit_device "$(cat "$2")" ;;
product:2) audit_product "$2" ;;
*) sed -n '4,6p' "$0" | sed 's/^# \{0,1\}//' >&2; exit 1 ;;
esac
