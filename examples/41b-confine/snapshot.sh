#!/system/bin/sh
# snapshot.sh - runs on the device, as root: print the raw security state, by sections.
#
# Usage: adb push snapshot.sh /data/local/tmp; adb shell su root sh /data/local/tmp/snapshot.sh
# secstate.py and secstate.sh do it, and turn the text into a report. Nothing is modified.
# Each section uses one or two commands only: a loop over 400 processes would take a minute.
echo "#lsm"
cat /sys/kernel/security/lsm; echo
cat /sys/fs/selinux/enforce; echo
grep -c . /sys/kernel/security/safesetid/uid_allowlist_policy 2>/dev/null
echo "#config"
zcat /proc/config.gz | grep -E "^(# )?CONFIG_"
echo "#sysctl"
grep -H . /proc/sys/kernel/*_restrict /proc/sys/kernel/*bpf_disabled /proc/sys/kernel/*_paranoid \
    /proc/sys/kernel/randomize_va_space /proc/sys/kernel/modules_disabled /proc/sys/kernel/sysrq \
    /proc/sys/kernel/panic_on_oops /proc/sys/kernel/io_uring_disabled /proc/sys/fs/protected_* \
    /proc/sys/fs/suid_dumpable /proc/sys/net/core/bpf_jit_harden /proc/sys/dev/tty/* \
    /proc/sys/vm/unprivileged_userfaultfd /proc/sys/vm/mmap_min_addr 2>/dev/null
echo "#namespaces"
ls -l /proc/[0-9]*/ns/* 2>/dev/null | grep -o "/proc/.*"
echo "#status"
grep -H -E "^(Name|VmSize|Uid|CapEff|Seccomp):" /proc/[0-9]*/status 2>/dev/null
echo "#cgroups"
grep -H . /sys/fs/cgroup/*/uid_*/pid_*/cgroup.freeze /sys/fs/cgroup/*/uid_*/pid_*/memory.current \
    /sys/fs/cgroup/*/uid_*/pid_*/memory.high /sys/fs/cgroup/*/uid_*/pid_*/memory.max 2>/dev/null
echo "#end"
