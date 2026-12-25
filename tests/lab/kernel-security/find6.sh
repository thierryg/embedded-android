#!/bin/bash
# find6.sh - search for cgroup BPF programs, crosvm sandbox, network namespaces and init rc confinement options
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
echo "== cgroup bpf attach"; grep -rnE "attachProgramToCgroup|attachProg|BPF_CGROUP_[A-Z0-9_]+" packages/modules/Connectivity/netd packages/modules/Connectivity/bpf --include=*.cpp --include=*.h --include=*.c | grep -v test | grep -v vmlinux | cut -c1-180 | head -40
echo "== crosvm"; grep -rnE "disable-sandbox|\"--.*sandbox|sandbox" packages/modules/Virtualization/android --include=*.rs --include=*.md --include=*.bp | cut -c1-160 | head
echo "== netns users"; grep -rnE "ip netns|netns|/proc/.*ns/net|enter_namespace" system/core/rootdir system/netd device packages/modules/Virtualization packages/modules/Connectivity --include=*.rc --include=*.cpp --include=*.java --include=*.sh --include=*.xml --include=*.py --include=*.rs | cut -c1-160| head -20
echo "== rc options"; grep -rhE "^\s+(task_profiles|memcg\.|namespace |enter_namespace|capabilities)" --include=*.rc system frameworks packages hardware device | sort | uniq -c | sort -rn | head -40
echo "== microdroid"; for f in $(ls ../../N/k/arch/arm64/configs ../../N/k/arch/x86/configs); do echo $f; done
grep -nE "_NS=|_NS |CGROUP|LSM|LANDLOCK|SECUR" ../../N/k/arch/arm64/configs/microdroid_defconfig
