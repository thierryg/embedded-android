#!/bin/bash
# who.sh - ask questions to the SELinux policy of a device.
#
# Usage: who.sh who TARGET CLASS PERMISSION    the domains that may do it, and the line that says so
#        who.sh can SOURCE [TARGET]            what a domain may do, by target and class
#        who.sh never SOURCE TARGET CLASS PERMISSION    the "neverallow" rules that forbid it
#        who.sh type NAME                      the attributes of a type, or the types of an attribute
#        who.sh stats                          the size of the policy
#
# The same program as who.py, in bash and awk; the notes of who.py apply, and EXTRA_CIL too.
set -euo pipefail
directory=${AA_WORK:-$HOME/android-lab}/sepolicy
case ${1:-}:$# in
    who:4 | never:5 | can:2 | can:3 | type:2 | stats:1) ;;
    *) sed -n '2,/^set/s/^# \{0,1\}//p' "$0" >&2; exit 1 ;;
esac
cd "$directory"

# columns: sort the lines, print them once, and align their fields (separated by tabs)
columns() {
    LC_ALL=C sort -u | awk -F '\t' '
    { line[NR] = $0; for (i = 1; i <= NF; i++) if (length($i) > width[i]) width[i] = length($i) }
    END {
        for (n = 1; n <= NR; n++) {
            count = split(line[n], field, "\t"); out = ""
            for (i = 1; i <= count; i++) out = out sprintf("%-*s", width[i] + 2, field[i])
            sub(/ +$/, "", out); print out
        }
        print NR " lines"
    }'
}

# shellcheck disable=SC2046  # the names of the files contain no space
answer=$(awk -v command="$1" -v a="${2:-}" -v b="${3:-}" -v c="${4:-}" -v d="${5:-}" '
# An expression is a list of tokens, token[ID, 1..]. member() evaluates it for one type: with
# this question, "and", "or" and "not" are those of awk, and no set is ever built.
function member(type,    word, op, result, value, n) {
    word = token[id, at++]
    if (word != "(") return word == "all" ? 1 : has(word, type)
    op = token[id, at]
    if (op == "and" || op == "or" || op == "not") at++; else op = "list"
    if (op == "and") result = 1
    while (token[id, at] != ")") {
        value = member(type)
        if (op == "and") result = result && value
        else if (op == "not") result = !value
        else result = result || value
    }
    at++
    return result
}
# has(NAME, TYPE): is TYPE in the attribute NAME, or is it NAME itself?
function has(name, type,    i, result, saved_id, saved_at) {
    if (!(name in expressions)) return name == type
    if ((name, type) in cache) return cache[name, type]
    saved_id = id; saved_at = at
    for (i = 1; i <= expressions[name] && !result; i++) { id = name SUBSEP i; at = 1; result = member(type) }
    id = saved_id; at = saved_at
    return cache[name, type] = result + 0
}
function short(name) { sub(/_20[0-9][0-9][0-9][0-9]$/, "", name); return name }
function named(name) { return name !~ /typeattr_/ && name !~ /_20[0-9][0-9][0-9][0-9]$/ }

/^;;\* lm/ { origin = $2 == "lmx" ? $4 ":" $3 : "-" }
!/^\(/ { next }
{ keyword = substr($1, 2); sub(/\)$/, "", keyword); statements[keyword]++ }
keyword == "type" { sub(/\)$/, "", $2); types[$2]; next }
keyword == "typepermissive" { sub(/\)$/, "", $2); permissive = permissive " " $2; next }
keyword == "typeattributeset" {
    expressions[$2]++; id = $2 SUBSEP expressions[$2]
    $1 = $2 = ""; sub(/\)[ \t]*$/, ""); gsub(/[()]/, " & ")
    n = split($0, words, " ")
    for (i = 1; i <= n; i++) token[id, i] = words[i]
    next
}
keyword == (command == "never" ? "neverallow" : "allow") {
    group = substr($4, 2); permissions = $0
    sub(/^[^(]*\([^(]*\([^(]*\(/, "", permissions); sub(/\)+[ \t]*$/, "", permissions)
    if (command == "who" && (group != b || index(" " permissions " ", " " c " ") == 0)) next
    if (command == "never" && (group != c || index(" " permissions " ", " " d " ") == 0)) next
    r++; source[r] = $2; target[r] = $3; class[r] = group; may[r] = permissions; from[r] = origin
}
END {
    if (command == "stats") {
        for (type in types) { n_types++; domains += has("domain", type); apps += has("appdomain", type) }
        for (name in expressions) attributes += named(name)
        printf "%7d types\n%7d named attributes\n%7d domains\n", n_types, attributes, domains
        printf "%7d domains of applications\n", apps
        n = split("allow allowx neverallow neverallowx dontaudit typetransition genfscon", words, " ")
        for (i = 1; i <= n; i++) printf "%7d %s statements\n", statements[words[i]], words[i]
        printf "%7d permissive domains:%s\n", split(permissive, words, " "), permissive
        exit
    }
    if (!(a in types) && !(a in expressions)) { print "who: " a " is neither a type nor an attribute" > "/dev/stderr"; exit 1 }
    for (i = 1; i <= r; i++) {
        if (command == "never" && has(source[i], a) && (target[i] == "self" ? a == b : has(target[i], b)))
            print from[i] "\tneverallow " short(source[i]) " " short(target[i]) ":" class[i]
        if (command == "who" && target[i] == "self") {
            if (has(source[i], a)) print a "\t" short(source[i]) " self\t" from[i]
        } else if (command == "who" && has(target[i], a)) {
            for (type in types) if (has(source[i], type)) print type "\t" short(source[i]) " " short(target[i]) "\t" from[i]
        } else if (command == "can" && has(source[i], a) && (b == "" || target[i] == b || (target[i] != "self" && has(target[i], b))))
            print short(target[i]) "\t" class[i] "\t" from[i] "\t" may[i]
    }
    if (command == "type" && a in types) { for (name in expressions) if (named(name) && has(name, a)) print name }
    else if (command == "type") { for (type in types) if (has(a, type)) print type }
}' $(cat order) ${EXTRA_CIL:-}) || exit 1
[ -n "$answer" ] || { echo nothing >&2; exit 1; }
[ "$1" = stats ] && echo "$answer" || columns <<<"$answer"
