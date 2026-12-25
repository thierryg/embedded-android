#!/bin/bash
# test.sh - check the package, then run the Flutter application and look at it from the system.
cd "$(dirname "$0")" && . ../lib.sh
apk=bin/cross.apk me=org.example.cross
expect "the package holds the engine and the compiled Dart code" "lib/x86_64/libapp.so lib/x86_64/libflutter.so" \
    "$(unzip -Z1 $apk 'lib/*' | sort | xargs)"
align=$(LD_LIBRARY_PATH=$AA_WORK/tools/lib64 "$AA_WORK/tools/bin/zipalign" -c -v -P 16 4 $apk | grep 'lib/')
grep -q BAD <<<"$align" && ko "badly aligned: $align" || ok "both libraries are on boundaries of 16 KB"

need_device
install_apk $apk >/dev/null
expect "the activity starts" "Status: ok" "$(sh_user "am start -W -n $me/.MainActivity")"
pid=$(sh_user "pidof $me")
for _ in $(seq 40); do
    out=$(sh_user "logcat -d -v raw --pid=$pid -s flutter:I")
    grep -q '^cross: ' <<<"$out" && break
    sleep 1
done
expect "Impeller draws, not Skia" "Using the Impeller rendering backend" "$out"
line=$(grep -m1 '^cross: ' <<<"$out")
expect "Dart called Java and C: ${line#cross: }" "channel [0-9.]+ us, ffi [0-9.]+ ns" "$line"
awk '{ exit !($3 * 1000 > 50 * $6) }' <<<"$line" && ok "a message costs much more than a direct call" ||
    ko "unexpected costs: $line"
threads=$(sh_root "cat /proc/$pid/task/*/comm" | sort -u | xargs)
expect "the engine has its own thread for drawing" "1\.raster" "$threads"
grep -q "1\.ui" <<<"$threads" && ko "a separate UI thread" || ok "Dart runs on the main thread of Android"
expect "the drawing goes to a layer of its own" "SurfaceView\[$me/" \
    "$(sh_user 'dumpsys SurfaceFlinger --list')"

# What accessibility sees: virtual nodes, that Flutter makes from its tree of semantics. Another
# application may take the screen of a shared device: bring ours back, and try again.
tree() { sh_user "am start -n $me/.MainActivity >/dev/null 2>&1; sleep 1; uiautomator dump $T/ui.xml >/dev/null && cat $T/ui.xml; rm -f $T/ui.xml" | sed 's/></>\n</g'; }
for _ in 1 2 3 4; do
    button=$(tree | grep -m1 'content-desc="Add"') || continue
    read -r x1 y1 x2 y2 < <(grep -oE 'bounds="[^"]*"' <<<"$button" | tr -c '0-9\n' ' ')
    sh_user "input tap $(((x1 + x2) / 2)) $(((y1 + y2) / 2))"
    text=$(tree | grep -oE 'count: [0-9]+')
    [ -n "$text" ] && [ "$text" != "count: 0" ] && break
done
expect "the button exists for accessibility services" 'class="android.widget.Button"' "$button"
expect "a tap changes the state" "count: [1-9]" "$text"
sh_user "am force-stop $me; pm uninstall $me; rm -f $T/cross.apk" >/dev/null
finish
