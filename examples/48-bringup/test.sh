#!/bin/bash
# test.sh - diagnose the recorded boots, then compare the HALs of the running device.
cd "$(dirname "$0")" && . ../lib.sh

# Seven boots of the virtual device without one HAL; the word that the report must contain.
while read -r name word; do
    a=$(./bootstop.py "data/$name.txt")
    expect "$name: $word" "$word" "$a"
    expect "$name: same report with bash" "^$" "$(./bootstop.sh "data/$name.txt" | diff - <(echo "$a"))"
done <<'E'
no-boot boot_progress_enable_screen
no-health IHealth service instance default isn't available
no-composer failed to get hwcomposer service
no-gralloc gralloc-mapper is missing
no-vulkan no suitable EGLConfig found
no-audio audioserver: in android::AudioFlinger::onFirstRef
no-power HintManagerService
E

need_device
command=${AA_ADB:-../cuttlefish/cvd.sh adb}
a=$(./hals.py "$command")
echo "$a" | cut -c1-150
expect "the device declares its HALs" "declared +[0-9]+ instances" "$a"
expect "same list with bash" "^$" "$(./hals.sh "$command" | diff - <(echo "$a"))"
finish
