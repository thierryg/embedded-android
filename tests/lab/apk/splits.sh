#!/bin/bash
# splits.sh - install split APKs with pm install sessions, then add a feature split and check dexopt
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/04b-apk-inspect; . ../lib.sh; need_device
D=/data/local/tmp/aaK; sh_user "mkdir -p $D"
for f in bin/splits/*.apk; do push $f $(basename $f); sh_user "mv $T/$(basename $f) $D/" ; done
sess() { id=$(sh_user "pm install-create -t $1" | grep -o '[0-9]*'); shift; for f in "$@"; do sh_user "pm install-write $id $f $D/$f"; done; sh_user "pm install-commit $id"; }
echo "--- master only"; sess "" base-master_3.apk
echo "--- three"; sess "" base-master_3.apk base-fr_3.apk base-x86_64_3.apk
sh_user "pm path org.example.sample; dumpsys package org.example.sample | grep -E 'splits=|equiredSplit|splitTypes'"
sh_user "am start -W -n org.example.sample/.extra.ExtraActivity"
echo "--- add feature"; id=$(sh_user "pm install-create -p org.example.sample" | grep -o '[0-9]*'); sh_user "pm install-write $id extra $D/extra-master_3.apk; pm install-commit $id"
sh_user "pm path org.example.sample; dumpsys package org.example.sample | grep -E 'splits='"
sh_user "am start -W -n org.example.sample/.extra.ExtraActivity" ; sleep 1; sh_user "logcat -d -s extra:I | tail -2"
sh_user "dumpsys package dexopt | grep -A9 'org.example.sample\]'"
sh_user "pm uninstall org.example.sample; rm -r $D"
