#!/bin/bash
# try2.sh - inspect static shared libraries with dumpsys, compile classpath, process maps and uninstall order
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/04b-shared-library
export AA_WORK=$LAB/w
. ../lib.sh; cd $REPO/examples/04b-shared-library
sh_user "dumpsys package org.example.greeting.app.static" | grep -iE -A4 "usesStatic|usesLibraryFiles|usesLibraries|signatures"
sh_user "dumpsys package libraries" | grep -A3 -i greeting
sh_user "dumpsys package org.example.greeting.ui_2" | sed -n '1,60p' | cut -c1-150
echo ---; sh_user "pm uninstall org.example.greeting.ui_1"
sh_user "pm uninstall --versionCode 1 org.example.greeting.ui"
echo --- compile; sh_user "cmd package compile -m speed -f org.example.greeting.app.static; dumpsys package dexopt" | grep -A8 "greeting.app.static"
sh_root 'f=$(find /data/app -path "*greeting.app.static*" -name base.odex); ls -l $f; oatdump --header-only --oat-file=$f | grep -a -iE "classpath|compiler-filter|concurrent"'
sh_user "pm compile -h" | head -3
sh_root 'cat /proc/$(pidof org.example.greeting.app.static)/maps' | grep greeting | awk '{print $2,$6}' | sort | uniq -c
sh_user "dumpsys package org.example.greeting.app.aar" | grep -iE "apkSigning|flags"
sh_user "pm uninstall org.example.greeting.app.static"
sh_user "pm uninstall --versionCode 1 org.example.greeting.ui; pm uninstall org.example.greeting.ui; pm uninstall --versionCode 2 org.example.greeting.ui ; pm list libraries | grep greeting"
