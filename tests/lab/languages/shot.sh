#!/bin/bash
# shot.sh - start a cross-platform application, then capture a screenshot, its view hierarchy and surfaces
. ../lib.sh
sh_user "am force-stop org.example.cross; am start -W -n org.example.cross/.MainActivity | grep -E 'State|Total'; sleep 2; screencap -p /data/local/tmp/m.png; dumpsys SurfaceFlinger --list | grep -i cross; uiautomator dump /data/local/tmp/m.xml >/dev/null; cat /data/local/tmp/m.xml | tr '>' '\n' | grep -i cross | cut -c1-330; dumpsys activity activities | grep topResumed"
adb pull /data/local/tmp/m.png push/m.png; sh_user "rm /data/local/tmp/m.png /data/local/tmp/m.xml"; mv $AA_WORK/cvd/push/m.png $AA_WORK/../M/m.png
