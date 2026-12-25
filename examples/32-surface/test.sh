#!/bin/bash
# test.sh - checks the layers in SurfaceFlinger, the pixels of the screen, and the frame counts.
cd "$(dirname "$0")" && . ../lib.sh
need_device
app=org.example.opal.surface
work=$(mktemp)
install_apk bin/opalsurface.apk

# pixel X Y: green / red and blue / green in the raw capture (16-byte header, 4 bytes per pixel).
# The color 0x102040 becomes darker if the system shows a dialog, but the ratios stay.
pixel() { python3 -I -c '
import struct, sys
data = open(sys.argv[1], "rb").read()
width = struct.unpack("<I", data[:4])[0]
at = 16 + 4 * (int(sys.argv[3]) * width + int(sys.argv[2]))
red, green, blue = data[at:at + 3]
print(round(green / max(red, 1)), round(blue / max(green, 1)))' "$work" "$1" "$2"; }

for _ in 1 2 3 4; do  # again if another application came to the front
    sh_user "input keyevent WAKEUP; logcat -c -b main; am force-stop $app
        am start -W -n $app/.SurfaceActivity >/dev/null; sleep 4"
    # The table of the composer: the name of a layer, then its line.
    layers=$(sh_root "dumpsys SurfaceFlinger --hwclayers" | grep -A1 "opal-")
    adb exec-out screencap >"$work" 2>/dev/null </dev/null
    [ -n "$layers" ] && [ "$(pixel 45 350)" = "2 2" ] && break
done
log=$(sh_user "logcat -d -s OpalSurface")
expect "120 frames" "OpalSurface: 120 frames" "$log"
expect "the times" "present, compared with the prediction: [+-][0-9.]+ ms" "$log"
sed -n 's/.*OpalSurface: /     /p' <<<"$log"
expect "the buffer is a layer of the composer" "\| +DEVICE \|.* 40 +100 +296 +356" "$layers"
expect "the color has no buffer" "\| +SOLID_COLOR \|" "$layers"
expect "the background that the processor painted" "^2 2$" "$(pixel 45 350)"
sh_user "input keyevent HOME; pm uninstall $app" >/dev/null
finish
