#!/bin/bash
# test.sh - run both versions on the sample, on the manifest of the device, and on the server.
cd "$(dirname "$0")" && . ../lib.sh
tmp=$(mktemp -d)
trap 'rm -r "$tmp"' EXIT

# both ARGS...: run the two versions, check that they print the same text, keep it in $out
both() {
    out=$(python3 manifest.py "$@" 2>&1)
    if [ "$out" = "$(./manifest.sh "$@" 2>&1)" ]; then ok "same output: $1 ${2##*/} ${3:-}"
    else ko "the two versions differ: $*"; fi
}

both summary sample.xml
echo "$out"
expect "it counts the projects" "projects +30" "$out"
both find sample.xml frameworks/base/core/java/android/os
expect "the longest path wins" "inside +core/java/android/os" "$out"
both find sample.xml packages/modules/adb/daemon
expect "a path is not always the name of the project" "project +platform/packages/modules/adb" "$out"

# A second manifest: one project removed, one project at another revision.
sed -e '/path="cts"/d' -e '/path="art"/s/revision="[0-9a-f]*"/revision="main"/' sample.xml > "$tmp/new.xml"
both diff sample.xml "$tmp/new.xml"
echo "$out"
expect "a missing project is reported" "removed +cts" "$out"
expect "a new revision is reported" "changed +art 17abc0efe3aa -> main" "$out"

full=$AA_WORK/cvd/manifest.xml
if [ -f "$full" ]; then
    both summary "$full"
    expect "the manifest of the device has more than 1000 projects" "projects +1[0-9]{3}" "$out"
else
    echo "no manifest of the device in $AA_WORK/cvd: skipped"
fi

if curl -fsS -m 20 -o /dev/null https://android.googlesource.com/platform/manifest 2>/dev/null; then
    ./manifest.sh get sample.xml packages/modules/adb/proto "$tmp/sh" | tee "$tmp/count"
    python3 manifest.py get sample.xml packages/modules/adb/proto "$tmp/py" | diff "$tmp/count" - &&
        ok "both versions download the same number of files"
    diff -r "$tmp/sh" "$tmp/py" && ok "the files are identical"
    expect "the sources are there" "message" "$(cat "$tmp"/py/*.proto)"
else
    echo "android.googlesource.com does not answer: download skipped"
fi
finish
