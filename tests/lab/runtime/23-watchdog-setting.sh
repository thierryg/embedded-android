#!/system/bin/sh
# 23-watchdog-setting.sh - device, root: does system_server_watchdog_timeout_ms change the delay in force? 61 s only: no risk of a kill
v() { dumpsys system_server_dumper --name com.android.server.Watchdog 2>&1 | grep -m1 WatchdogTimeoutMillis; }
echo "start:   $(v)"
settings put global system_server_watchdog_timeout_ms 61000
for t in 1 3; do sleep $t; echo "after +$t s: $(v)"; done
settings delete global system_server_watchdog_timeout_ms; sleep 3
echo "deleted: $(v) setting=$(settings get global system_server_watchdog_timeout_ms)"
