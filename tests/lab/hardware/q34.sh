#!/system/bin/sh
# q34.sh - list codec processes with their sandbox, SELinux context and media configuration files
getprop | grep -E 'media|codec|transcod' | grep -v 'mediaprovider'
for p in media.swcodec media.extractor mediaserver; do pid=$(pidof $p | cut -d' ' -f1); echo "$p $pid"; grep -E 'Seccomp:|NoNewPrivs|CapEff|Threads' /proc/$pid/status; cat /proc/$pid/attr/current; echo; done
ps -AZ | grep -E 'media|drm|c2|codec|cas'
ls -la /vendor/etc/media_codecs*.xml /vendor/etc/media_profiles* /vendor/etc/seccomp_policy /system/etc/seccomp_policy
grep -v '^#' /vendor/etc/media_codecs.xml | sed -n '/<Include/p;/<MediaCodecs/p;/<Settings/,/Settings>/p' | tail
grep -n cuttlefish -B2 -A12 /vendor/etc/media_codecs*.xml | head -40
dumpsys media.player -h 2>&1 | head
