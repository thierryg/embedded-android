#!/bin/bash
# denials.sh - group the refusals of SELinux, propose a rule, and look for a "neverallow".
#
# Usage: denials.sh [FILE]        FILE: a saved log; without it, the log of the device
#
# A proposal is a starting point, never a patch: see the questions of the chapter.
# The search of the "neverallow" needs the files of fetch.sh. For a domain that is not yet in the
# device: EXTRA_CIL=$AA_WORK/sepolicy/build/extra.cil ./denials.sh (a result of compile.sh).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib.sh"
if [ $# = 1 ]; then log=$(cat "$1"); else need_device; log=$(sh_root 'logcat -d -b all -s auditd'); fi

# [snippet:group]
# One line per group: number, source, target, class, permissions, permissive, program and object.
groups=$(grep -E 'avc: +denied' <<<"$log" | awk '
function field(name) { return match($0, " " name "=[^ ]*") ? substr($0, RSTART + length(name) + 2, RLENGTH - length(name) - 2) : "" }
function type(context, part) { split(context, part, ":"); return part[3] }
{
    source = type(field("scontext")); target = type(field("tcontext"))
    if (target == source) target = "self"
    key = source "\t" target "\t" field("tclass")
    match($0, /[{][^}]*[}]/); n = split(substr($0, RSTART + 1, RLENGTH - 2), words, " ")
    for (i = 1; i <= n; i++) if (!seen[key, words[i]]++) permissions[key] = permissions[key] " " words[i]
    count[key]++
    if (field("permissive") == "1") permissive[key] = "permissive"
    object = field("path") field("name"); gsub(/"/, "", object)
    program = field("comm"); gsub(/"/, "", program)
    example[key] = program (program && object ? ": " : "") object
}
END { for (key in count) print count[key] "\t" key "\t" substr(permissions[key], 2) "\t" (key in permissive ? "permissive" : "enforced") "\t" example[key] }' |
    sort -t "$(printf '\t')" -k1,1nr -k2)
# [/snippet]
[ -n "$groups" ] || { echo "no refusal"; exit 0; }
while IFS=$'\t' read -r count source target class permissions mode example; do
    printf '%4d %-9s %s\n' "$count" "$mode" "$example"
    set -- $permissions
    [ $# = 1 ] || permissions="{ $permissions }"
    echo "     allow $source $target:$class $permissions;"
    [ -f "$AA_WORK/sepolicy/order" ] || continue
    [ "$target" != self ] || target=$source
    for permission in "$@"; do
        "$here/who.sh" never "$source" "$target" "$class" "$permission" 2>/dev/null | grep -v ' lines$' || true
    done | sort -u | sed 's/^\([^ ]*\) *\(.*\)/     FORBIDDEN by \1: \2/'
done <<<"$groups"
