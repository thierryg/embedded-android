#!/bin/bash
# try3.sh - check which signature changes pm accepts on update, including rotated and hybrid keys
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w
cd $REPO/examples/04b-shared-library; . ../lib.sh
K=$AA_WORK/K
show() { sh_user "dumpsys package org.example.greeting.app.jar" | grep -E "apkSigningVersion|signatures="; }
sh_user "pm uninstall org.example.greeting.app.jar"
# k0 only
docker run --rm -u $(id -u) -v $K:$K -w $K android-lab ./as.sh sign --key k0.pk8 --cert k0.x509.pem --out k0.apk in.apk
docker run --rm -u $(id -u) -v $K:$K -w $K android-lab ./as.sh sign --key k1.pk8 --cert k1.x509.pem --out k1.apk in.apk
for f in k1 k0 all k0 k1; do echo "-- $f"; push $K/$f.apk; sh_user "pm install -r $T/$f.apk"; show; done
sh_user "pm uninstall org.example.greeting.app.jar"
for f in k0 hybrid k0; do echo "-- $f"; push $K/$f.apk; sh_user "pm install -r $T/$f.apk"; show; done
sh_user "pm get-app-links org.example.greeting.app.jar"
sh_user "pm uninstall org.example.greeting.app.jar; rm $T/k0.apk $T/k1.apk $T/all.apk $T/hybrid.apk"
sha256sum $K/k0.x509.pem >/dev/null; for c in k0 k1 c1 pq1; do openssl x509 -in $K/$c.x509.pem -outform DER 2>/dev/null | sha256sum | sed "s/-/$c/"; done
tail -3 $AA_WORK/../K/sys1.log
