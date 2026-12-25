#!/system/bin/sh
# 22-specialization.sh - device, root: identity, capabilities, seccomp, cgroup and mounts of the zygotes and of their children
Q=$(pidof com.android.systemui); Z=$(pidof zygote64); W=$(pidof webview_zygote); A=$(pidof com.android.settings)
for q in $Z $W $Q $A $(pidof system_server) 1 ; do echo "== $q $(cat /proc/$q/attr/current | tr '\0' ' ')"
grep -E "^(Uid|Gid|Groups|Seccomp|CapEff|CapBnd|NoNewPrivs)" /proc/$q/status | tr "\n" " "; echo; readlink /proc/$q/ns/mnt;  cat /proc/$q/cgroup | tr "\n" " "; echo; done
wc -l < /proc/$Q/mountinfo; wc -l < /proc/$Z/mountinfo
cut -d" " -f4- /proc/$Z/mountinfo|sort > /data/local/tmp/ma; cut -d" " -f4- /proc/$A/mountinfo |sort > /data/local/tmp/mb
diff /data/local/tmp/ma /data/local/tmp/mb| grep "^[<>]" | cut -c1-200| head -40; rm /data/local/tmp/ma /data/local/tmp/mb
nsenter -t $A -m ls /data/data | head; getprop | grep -i isolat
cat /proc/$Z/maps | grep -c . ; ls -l /proc/$Z/fd | awk '{print $NF}' | sort | uniq -c | sort -rn | head -40
