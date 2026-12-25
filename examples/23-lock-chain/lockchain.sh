#!/bin/bash
# lockchain.sh [FILE] - who blocks whom in a dump of the threads of ART.
#
# FILE is a trace of /data/anr or a file of the dropbox (default: standard input). For each thread
# that waits for a lock, print the chain of the owners down to the thread that really works, with
# the first line of its stack. Same output as lockchain.py.
awk '
# Print a blocked thread, then the owner of its lock, until one that is not blocked.
function chain(key,    n, seen, indent) {
    for (n = 0; key in name; n++) {
        indent = sprintf("%" 2 * n "s", "")
        if (key in seen) { print indent "\"" name[key] "\" again: DEADLOCK"; return }
        seen[key] = 1
        if (!(key in owner)) { print indent "\"" name[key] "\" " state[key] " " top[key]; return }
        print indent "\"" name[key] "\" waits for " lock[key] ", held by"
        key = owner[key]
    }
}
/^----- pid / { process = $3 }
/^".*".* tid=[0-9]+ / {
    key = $0; sub(/.* tid=/, "", key); split(key, f, " "); key = process " " f[1]
    order[++count] = key; state[key] = f[2]; top[key] = ""
    name[key] = $0; sub(/^"/, "", name[key]); sub(/".*/, "", name[key])
    next
}
/^[ \t]*$/ { key = "" }
key == "" { next }
{ sub(/^[ \t]+/, "") }
/^at / && top[key] == "" { top[key] = $0 }
/^- waiting to lock </ && / held by thread / {
    text = $0; sub(/.*\(a /, "", text); sub(/\).*/, "", text); lock[key] = text
    text = $0; sub(/.* held by thread /, "", text); owner[key] = process " " text + 0
    blocked++
}
END {
    for (k in owner) owned[owner[k]] = 1
    for (i = 1; i <= count; i++) {
        k = order[i]
        # The start of a chain; in a deadlock every thread is an owner, so take them all.
        if (k in owner && (!(k in owned) || owner[owner[k]] == k)) chain(k)
    }
    print count + 0 " threads, " blocked + 0 " blocked"
}' "$@"
