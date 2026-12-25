#!/bin/bash
# ack_diff.sh - what Android changed in one directory of Linux (bash version of ack_diff.py).
#
# Usage: ack_diff.sh [-n] DIRECTORY...      for example: ack_diff.sh mm drivers/android
set -euo pipefail
LINUX=52386a7b1beb0a7cb5a304935f73c157109c09ad      # Linux 6.18.32
ANDROID=7db742ad9d16a7d148b90d8d776f0dcf046bd2c0    # the kernel of the device
URL=https://android.googlesource.com/kernel/common/+archive
files=
[ "${1:-}" = -n ] && { files=1; shift; }
[ $# -gt 0 ] || { sed -n '2,4s/^# //p' "$0"; exit 1; }
work=$(mktemp -d)
trap 'rm -rf "${work:?}"' EXIT

# Unpack one directory of one commit: fetch COMMIT DIRECTORY TARGET
fetch() {
    mkdir -p "$3"
    curl -fsS --retry 3 --retry-delay 20 "$URL/$1/$2.tar.gz" -o "$work/a.tar.gz" ||
        { echo "$2: cannot download" >&2; exit 1; }
    tar -xzf "$work/a.tar.gz" -C "$3"
}

[ "$files" ] || printf '%-26s%8s%6s%6s%9s%9s\n' directory changed new gone added removed
n=0
for name; do
    n=$((n + 1))
    fetch $LINUX "$name" "$work/$n/old"
    fetch $ANDROID "$name" "$work/$n/new"
    # one line for each file: state, lines added, lines removed, name
    (
        cd "$work/$n"
        diff=(git diff --no-index --no-renames)
        paste <("${diff[@]}" --name-status old new) <("${diff[@]}" --numstat old new) || true
    ) | awk -F'\t' -v dir="$name" -v files="$files" '
        { state = substr($1, 1, 1); path = $2; sub(/^[^\/]*\//, "", path) }
        files { printf "%s %7d%7d  %s/%s\n", state, $3, $4, dir, path; next }
        { count[state]++; added += $3; removed += $4 }
        END { if (!files) printf "%-26s%8d%6d%6d%9d%9d\n",
                          dir, count["M"], count["A"], count["D"], added, removed }'
done
