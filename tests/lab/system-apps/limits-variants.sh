#!/bin/bash
# limits-variants.sh - which line of examples/41b-confine/limits.rc prevents init from starting the service?
#
# Installs one service with all the lines, one without each line, and one with each line alone,
# on the second device, then starts them one after another and prints what init says.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB
export AA_WORK=$S/w CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
cd $REPO/examples/41b-confine && . ../lib.sh
CVD=../cuttlefish/cvd.sh rc=$AA_WORK/variants.rc
lines=("capabilities" "task_profiles ServiceCapacityLow LowIoPriority" "memcg.limit_in_bytes 67108864"
    "oom_score_adjust -800" "rlimit nproc 64 64" "rlimit nofile 256 256" "namespace mnt")
# service NAME LINE...: write one service
service() {
    echo "service $1 /system/bin/sleep 1000"
    printf '    %s\n' "user 2950" "group 2950" "seclabel u:r:su:s0" disabled oneshot "${@:2}"
}
names=(opal_all opal_none)
{
    service opal_all "${lines[@]}"
    service opal_none
    for i in "${!lines[@]}"; do
        others=("${lines[@]}"); unset "others[$i]"
        service "opal_without$i" "${others[@]}"; service "opal_only$i" "${lines[$i]}"
        names+=("opal_without$i" "opal_only$i")
    done
} > "$rc"
booted() { until [ "$(adb shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do $CVD adb connect 127.0.0.1:6521 >/dev/null 2>&1; sleep 1; done; }
as_root() { adb root >/dev/null; sleep 2; $CVD adb connect 127.0.0.1:6521 >/dev/null; }
$CVD start || exit 1
trap '$CVD stop >/dev/null' EXIT
as_root; adb remount -R 2>&1 | tail -1; sleep 5; booted; as_root; adb remount 2>&1 | tail -1
push "$rc" variants.rc
sh_root "cp $T/variants.rc /system/etc/init/variants.rc; chmod 644 /system/etc/init/variants.rc; restorecon /system/etc/init/variants.rc"
adb reboot; sleep 5; booted
for name in "${names[@]}"; do
    i=${name##*[a-z]}
    sh_root "start $name >/dev/null 2>&1; sleep 0.5; echo \"\$(getprop init.svc.$name) \$(getprop init.svc_debug_pid.$name) $name\"" | tr '\n' ' '; echo "${i:+(${lines[$i]})}"
done
echo "== kernel log"; sh_root "dmesg | grep -E 'opal_|uid_2950|processgroup|libprocess' | grep -v audit | cut -c1-260" | head -90
echo "== denials"; sh_root "dmesg | grep avc | grep -E 'init|2950' | cut -c1-260" | sort -u -k6 | head -20
echo "== end"
