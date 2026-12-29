#!/bin/bash
# test.sh - compare both programs on real screens and at the limits of each class.
cd "$(dirname "$0")" && . ../lib.sh
mkdir -p bin

# The sizes of the slides of 2014, screens of today, and the limits of the classes at 160 dpi.
for screen in 240x320:120 320x480:160 480x800:240 720x1280:320 800x1280:160 1080x2400:420 1440x3120:560 \
        1920x1080:160 3840x2160:320 599x479:160 600x480:160 840x900:160 1200x900:160 1600x1000:160 \
        469x300:160 470x300:160 640x480:160 960x720:160 1080x2400:700; do
    ./screen.py "${screen%:*}" "${screen#*:}" >bin/py.txt
    if ./screen.sh "${screen%:*}" "${screen#*:}" | diff - bin/py.txt; then ok "same answer for $screen"
    else ko "different answers for $screen"; fi
done

phone=$(./screen.py 1080x2400 420)
echo "$phone"
expect "420 dpi: 2.625 pixels, 411 x 914 dp" "411 x 914 dp" "$phone"
expect "420 dpi takes the images of the next density" "xxhdpi" "$phone"
expect "599 dp is compact" "compact width, compact height" "$(./screen.py 599x479 160)"
expect "600 dp is medium" "medium width, medium height" "$(./screen.py 600x480 160)"
expect "above the last density, the largest images" "xxxhdpi" "$(./screen.py 1080x2400 700)"
for bad in "1080 420" "1080x2400" "0x10 160"; do
    read -ra args <<<"$bad"
    if ./screen.py "${args[@]}" 2>/dev/null || ./screen.sh "${args[@]}" 2>/dev/null; then ko "accepted: $bad"
    else ok "refused: $bad"; fi
done
finish
