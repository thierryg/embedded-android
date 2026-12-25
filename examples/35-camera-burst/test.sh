#!/bin/bash
# test.sh - send a burst and check that every picture has the exposure of its own request.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/burst
out=$(sh_user "timeout 40 $T/burst -n 10 -j $T/burst.jpg")
echo "$out"
expect "a back camera exists" "^camera 0 +back" "$out"
expect "no frame is lost" "^10 images, 10 results, 0 failures" "$out"
# columns: frame, asked, used, brightness; the exposures of the second half repeat the first
if awk '$1 ~ /^[0-9]+$/ && NF == 7 && $2 != $3 { bad = 1 } END { exit bad }' <<<"$out"
then ok "the sensor used the exposure of each request"; else ko "an exposure is different"; fi
if awk '$1 ~ /^[0-4]$/ && NF == 7 { if ($4 <= last) bad = 1; last = $4 } END { exit bad }' <<<"$out"
then ok "the pictures get brighter with the exposure"; else ko "wrong order of brightness"; fi
expect "the JPEG file is a JPEG" "^ffd8" "$(sh_user "xxd -p -l 4 $T/burst.jpg")"
expect "the service lists our session" "burst|client.pid|com.android.shell" \
    "$(sh_root 'dumpsys media.camera | grep -m 3 "CONNECT device 0"')"
sh_user "rm $T/burst $T/burst.jpg"
finish
