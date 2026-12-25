#!/bin/bash
# nohal3.sh - the same without the feature file of the NPU, then gatekeeper alone, then KeyMint alone.
# Used by: ch. 48, last three lines of the table.
# nohal3.sh - as nohal2.sh, with the feature file of the NPU removed too; gatekeeper, then KeyMint alone;
# the kernel log is read on the host, because no adb answers without KeyMint.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
C=$REPO/examples/cuttlefish/cvd.sh
O=$AA_WORK/h/nohal; mkdir -p $O
trap '$C stop; $C start --resume=false; $C stop' EXIT      # leave clean disks
$C start --resume=false
boot() { # wait for the end of a boot, at most $1 s; print the time or "no"
    local t=0
    sleep 8
    while [ $t -lt $1 ]; do
        [ "$(timeout 8 $C adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ] && { echo "$t"; return; }
        sleep 3; t=$((t + 3))
    done
    echo no
}
try() { # NAME PATTERN...: move the packages away, reboot, note the result, put them back
    local n=$1; shift
    echo "-- $n: $*"
    $C sh "cd /vendor/apex; for f in $*; do mv \$f /vendor/saved/; done; ls /vendor/saved | wc -l; sync"
    timeout 60 $C adb reboot
    r=$(boot 90)
    echo "== $n: $r"
    timeout 30 $C adb logcat -d -b all > $O/3-$n.log 2>/dev/null
    timeout 20 $C adb shell service list > $O/3-$n.services 2>/dev/null
    timeout 20 $C log kernel > $O/3-$n.kernel 2>/dev/null; timeout 20 $C log logcat > $O/3-$n.hostlog 2>/dev/null
    grep -aE "Waited one second for|FATAL EXCEPTION IN SYSTEM" $O/3-$n.log | sed 's/^[0-9-]* [0-9:.]* *[0-9]* *[0-9]* //' | sort | uniq -c | sort -rn | head -6 | cut -c1-200
    timeout 60 $C adb root >/dev/null 2>&1 || { echo "no adb any more, end"; exit; }; sleep 2
    $C sh "mount -o remount,rw /vendor 2>/dev/null; mv /vendor/saved/*.apex /vendor/apex/; ls /vendor/saved | wc -l; sync"
}
timeout 60 $C adb root; sleep 3; timeout 60 $C adb remount 2>&1 | tail -1
timeout 60 $C adb reboot; echo "after remount: $(boot 120)"
timeout 60 $C adb root; sleep 3; timeout 60 $C adb remount 2>&1 | tail -1
$C sh 'touch /vendor/x && echo writable; rm -f /vendor/x; mkdir -p /vendor/saved' | tee $O/w
grep -q writable $O/w || exit 1
a=com.android.hardware g=com.google.cf
$C sh 'mkdir -p /vendor/kept; mv /vendor/etc/permissions/android.hardware.npu.xml /vendor/kept/'
try optional "$a.drm*" $g.bt.apex $a.wifi.apex $g.wifi.apex $g.rild.apex $g.wpa_supplicant.apex \
    'com.google.emulated.camera*' $a.usb.apex $a.thermal.apex $g.light.apex $a.vibrator.apex $a.memtrack.apex \
    $a.gnss.apex $a.nfc.apex $a.uwb.apex $a.cas.apex $g.identity.apex $g.oemlock.apex $a.weaver.cf.apex \
    $a.secure_element.apex $a.authsecret.apex $a.rebootescrow.apex $a.tetheroffload.apex $a.threadnetwork.apex \
    $a.contexthub.apex $g.confirmationui.apex $g.ir.apex $a.npu.cf.apex $a.dumpstate.apex $a.net.nlinterceptor.apex \
    $a.input.processor.apex
try gatekeeper "$a.gatekeeper*"
try keymint "$a.keymint*"
