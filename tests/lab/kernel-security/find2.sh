#!/bin/bash
# find2.sh - search AOSP for namespaces, minijail, crosvm sandbox, kernel sysctls and security tests
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
echo "== namespaces in zygote_next"; grep -rnE "NEWPID|NEWUSER|NEWNET|NEWNS|NamespaceFlags|namespace" system/zygote/zygote/src/*.rs | cut -c1-170 | head -40
echo "== minijail uses"; grep -rnE "minijail" --include=*.cpp --include=*.rs --include=*.bp --include=*.rc --include=*.cc system/core system/libhidl frameworks/native frameworks/av packages/modules device hardware art system/security system/netd | grep -v testdata | cut -c1-150 | head -40
echo "== crosvm sandbox"; grep -rniE "sandbox|disable-sandbox" packages/modules/Virtualization/android/virtmgr/src/crosvm.rs | head
echo "== sysctls"; grep -rnE "kptr_restrict|dmesg_restrict|perf_event_paranoid|unprivileged_bpf|io_uring_disabled|unprivileged_userfaultfd|hidepid|protected_|mmap_rnd|sysrq|modules_disabled|suid_dumpable|bpf_jit_harden" system/core/rootdir system/core/init system/bpf packages/modules/Connectivity/netbpfload packages/modules/Connectivity/bpf packages/modules/Virtualization/*/ --include=*.rc --include=*.cpp --include=*.rs | grep -v test | cut -c1-190 | head -50
echo "== vts/cts kernel security"; ls test/vts-testcase/kernel test/vts-testcase 2>/dev/null; ls cts/tests/tests/security/src/android/security/cts 2>/dev/null | head -80; ls cts/hostsidetests/security/src/android/security/cts | head -50
