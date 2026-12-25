#!/bin/bash
# test.sh - wake locks, a job, alarms, then the same alarms when the device enters Doze.
cd "$(dirname "$0")" && . ../lib.sh
need_device
app=org.example.opal.power

# Leave the device as it was, also when the test is interrupted.
restore() {
    sh_root "dumpsys deviceidle unforce; dumpsys deviceidle disable" >/dev/null
    sh_user "pm uninstall $app" >/dev/null
    sh_root "rm -f $T/wakelock $T/opalpower.apk"
}
trap restore EXIT

# --- 1. wake locks
# The statistics keep the locks of the previous runs: $$ makes the names of this run unique.
push bin/wakelock
row() { sh_root "$1; dumpsys suspend_control_internal --wakelocks" | grep " $2 " | tail -1 | tr -s ' '; }
held=$(row "$T/wakelock service opal_held_$$ 2 >/dev/null & sleep 1" opal_held_$$); echo "$held"
expect "the suspend service lists our lock" "Native \| Active" "$held"
dead=$(row "$T/wakelock service opal_dead_$$ 60 >/dev/null & sleep 1; kill -9 \$!; sleep 1" opal_dead_$$); echo "$dead"
expect "it releases the lock of a dead process" "Native \| Inactive" "$dead"
kernel=$(sh_root "$T/wakelock kernel opal_kernel 1 >/dev/null & sleep 0.5; cat /sys/power/wake_lock; wait")
expect "a lock of the kernel is a line of a file" "opal_kernel" "$kernel"

# --- 2. a job waits for its constraints
install_apk bin/opalpower.apk >/dev/null
sh_user "logcat -c -b main; appops set $app SCHEDULE_EXACT_ALARM allow"
for try in 1 2 3; do
    sh_user "am broadcast -a $app.SCHEDULE -n $app/.Commands --ei seconds 600; sleep 1" >/dev/null
    log=$(sh_user "logcat -d -s OpalPower -v raw")
    grep -q scheduled <<<"$log" && break
done
job=$(sh_user "dumpsys jobscheduler $app" | sed -n '/JOB #/,/^$/p')
grep -E "Requires:|satisfied constraints" <<<"$job"
expect "the device is in use: the job waits" "Unsatisfied constraints:.* IDLE" "$job"
expect "run -s respects the constraints" "constraints" "$(sh_user "cmd jobscheduler run -s $app 28 2>&1")"
expect "run -f ignores them" "Running job .FORCED." "$(sh_user cmd jobscheduler run -f $app 28)"
expect "the job has run" "job 28 running" "$(sh_user "sleep 1; logcat -d -s OpalPower -v raw")"

# --- 3. alarms: minutes before each of the three can arrive, awake then in Doze
alarms() {
    sh_user "dumpsys alarm" | awk -v app="$app}" '
        index($0, "Alarm{") { mine = index($0, app) }
        mine && /type=ELAPSED/  { exact = /window=0/ ? "exact" : "window"; idle = $0; sub(/.*flags=/, "", idle) }
        mine && /whenElapsed=/ && !/policy/ { sub(/.*whenElapsed=/, ""); print exact, "flags=" idle, "in", $1 }'
}
echo "awake:"; before=$(alarms); echo "$before"
expect "three alarms, one of them exact" "exact flags=0x5" "$before"
sh_root "dumpsys deviceidle enable; dumpsys deviceidle force-idle"
state=$(sh_root "dumpsys deviceidle get deep")
echo "in Doze ($state):"; during=$(alarms); echo "$during"
expect "Doze is on" "IDLE" "$state"
sh_root "dumpsys deviceidle unforce; dumpsys deviceidle disable" >/dev/null
[ "$before" != "$during" ] && ok "Doze moved an alarm" || ko "Doze did not change the alarms"
finish
