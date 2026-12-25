#!/bin/bash
# test.sh - a small file whose results are known, then the frames of Settings while it scrolls.
cd "$(dirname "$0")" && . ../lib.sh
# both FILE [--frames]: the result, if the two versions agree
both() {
    local python bash
    python=$(python3 framestats.py ${2:-} <"$1" 2>&1)
    bash=$(bash framestats.sh ${2:-} <"$1" 2>&1)
    if [ "$python" = "$bash" ]; then
        echo "$python"
    else
        echo "the two versions differ"
    fi
}
out=$(both sample.txt --frames)
expect "a frame with a flag, or not finished, is ignored" "^2 frames, 1 after their deadline" "$out"
expect "the late frame" "frame +103 +32.7 ms late" "$out"
expect "the phase that is responsible" "^animation +1.0 +21.0 +21.0" "$out"

need_device
work=$(mktemp)
for _ in 1 2 3; do  # again if another application came to the front
    sh_user "am start -W -n com.android.settings/.Settings >/dev/null; sleep 1
    dumpsys gfxinfo com.android.settings reset >/dev/null
    for i in 1 2 3; do
        input swipe 360 1000 360 400 300; input swipe 360 400 360 1000 300
    done
    sleep 1; dumpsys gfxinfo com.android.settings framestats; input keyevent HOME" >"$work"
    out=$(both "$work")
    [ "$out" = "framestats: no frame" ] || break
done
echo "$out"
expect "real frames" "^[1-9][0-9]* frames" "$out"
finish
