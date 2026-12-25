#!/bin/bash
# test.sh - packs with both versions of the tool, then breaks an archive in all the ways that
# "bootanimation" accepts without a message. No device: ../31-product plays the animation.
cd "$(dirname "$0")" && . ../lib.sh
work=$(mktemp -d)

# both FILE.zip: check it with Python and with bash; same output, same status. Prints the output.
both() {
    local py=0 sh=0
    ./bootanim.py check "$1" >"$work/py" 2>&1 || py=$?
    ./bootanim.sh check "$1" >"$work/sh" 2>&1 || sh=$?
    cmp -s "$work/py" "$work/sh" && [ "$py" = "$sh" ] || echo "different: $(cat "$work/sh")"
    cat "$work/py"
}

./bootanim.py pack bin/pieces "$work/py.zip"
./bootanim.sh pack bin/pieces "$work/sh.zip"
expect "same files, in the same order" "^same$" \
    "$(cmp <(zipinfo -1 "$work/py.zip") <(zipinfo -1 "$work/sh.zip") && echo same)"
expect "nothing is compressed" "^[0-9]+$" \
    "$(zipinfo "$work/sh.zip" | awk '/^-/ { n++; if ($6 != "stor") bad = 1 } END { if (!bad) print n }')"
good=$(both "$work/py.zip"); echo "$good"
expect "a good archive" " 0 errors$" "$good"
expect "the two versions agree" "^0$" "$(grep -c different <<<"$good")"

# broken NAME PATTERN COMMAND: copy the directory, run COMMAND in it, check the archive.
broken() {
    cp -r bin/pieces "$work/$1"
    (cd "$work/$1" && eval "$3")
    ./bootanim.py pack "$work/$1" "$work/$1.zip" >/dev/null
    local out; out=$(both "$work/$1.zip")
    if grep -q different <<<"$out"; then ko "$1: $out"; else expect "$1" "$2" "$out"; fi
}
broken "no-end-of-line" "no end of line" 'printf %s "$(cat desc.txt)" >desc.tmp; mv desc.tmp desc.txt'
broken "unknown-line" "not understood" 'echo "x 1 2 part0" >>desc.txt'
broken "missing-part" "part9" 'echo "p 1 0 part9" >>desc.txt'
broken "not-a-png" "PNG" 'echo hello >part0/0000.png'
cp "$work/py.zip" "$work/deflate.zip"
(cd bin/pieces && zip -q -9 "$work/deflate.zip" part0/*)
expect "compressed images" "compressed" "$(both "$work/deflate.zip")"
finish
