#!/system/bin/sh
# t40a.sh - print SELinux context, UID, capabilities, seccomp and mount namespace of main system processes
for n in init system_server zygote64 zygote_next keystore2 netd vold adbd surfaceflinger logd com.android.systemui com.android.launcher3 com.android.settings com.android.phone android.hardware.security.keymint-service lmkd audioserver mediaserver media.swcodec statsd webview_zygote installd storaged gatekeeperd; do
 for p in $(pidof $n); do
 echo "$n $p $(cat /proc/$p/attr/current | tr -d '\0') uid=$(stat -c %u /proc/$p) $(grep -E '^(CapEff|CapBnd|CapAmb|Seccomp|NoNewPrivs|Seccomp_filters)' /proc/$p/status | tr -s '\t\n' '  ') ns=$(readlink /proc/$p/ns/mnt)"; done; done
echo; for z in $(pidof zygote64) $(pidof webview_zygote); do cat /proc/$z/status | grep -E 'Groups|Uid|Gid'; done
id shell; id radio; cat /system/etc/passwd /vendor/etc/passwd /product/etc/passwd /system_ext/etc/passwd /odm/etc/passwd 2>/dev/null | head -20
cat /system/etc/group /vendor/etc/group 2>/dev/null | head
ls -l /system/etc/fs_config* /vendor/etc/fs_config* /system/bin/run-as /system/bin/simpleperf_app_runner /system/bin/ping /system/xbin 2>/dev/null
getcap -r /system /vendor /apex 2>/dev/null | head -20
