#!/bin/bash
# pol.sh - search the SELinux policy for rules on perf, BPF, io_uring, ptrace, modules and cgroups
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp/system/sepolicy
echo "== TIOCSTI"; grep -rn "TIOCSTI" private public | head
echo "== syslog_read"; grep -rn "syslog_read\|syslog_mod" private public --include=*.te | head -14
echo "== perf_event"; grep -rn "perf_event" private public --include=*.te | head -20
echo "== bpf"; grep -rnE ":bpf |prog_load" private public --include=*.te | head -20
echo "== io_uring"; grep -rn "io_uring" private public | head -20
echo "== module_load"; grep -rn "module_load" private public vendor --include=*.te | head
echo "== link"; grep -rnE "\blink\b" private --include=*.te | head -20
echo "== lnk_file"; grep -nE -B4 "lnk_file" private/domain.te | grep -iE "symlink|lnk_file|neverallow" | head -20
echo "== ptrace"; grep -rnE "neverallow.*ptrace|process ptrace" private public --include=*.te | head -20
echo "== userns/capability"; grep -rn "user_namespace\|cap_userns" private public | head
echo "== lockdown / integrity"; grep -rn "lockdown" private public | head -5
echo "== cgroup"; grep -nE "cgroup" private/genfs_contexts private/file_contexts | head -20; grep -rn "cgroup" private/domain.te | head -20
