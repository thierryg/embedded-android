#!/bin/bash
# test.sh - check the comparison tool, the shared memory program and the module with a hook.
cd "$(dirname "$0")" && . ../lib.sh

# The archives come from android.googlesource.com, a few hundred kB.
if a=$(./ack_diff.py kernel/power) && b=$(./ack_diff.sh kernel/power); then
    echo "$a"
    expect "one file added by Android in kernel/power" "kernel/power +11 +1 +0 +604 +86" "$a"
    expect "same result with bash" "$a" "$b"
fi

expect "the hook is not exported by the GKI for x86_64" \
    "__tracepoint_android_vh_meminfo_proc_show.*undefined" "$(cat bin/gki.log)"
if [ -f bin/meminfo_hook.ko ] && [ -w /dev/kvm ] &&
   command -v qemu-system-x86_64 >/dev/null; then
    out=$(./hookvm.sh bin/meminfo_hook.ko)
    echo "$out"
    expect "the hook adds a line to /proc/meminfo" "OpalBuffers: +42 kB" "$out"
    expect "the line disappears with the module" "after: 0 line" "$out"
    expect "the kernel reports no error" "^0$" "$(grep -cE 'BUG|WARNING|Oops' <<<"$out")"
else
    echo "no kernel with all the hooks: run make hook"
fi

need_device
push bin/shared
trap 'sh_root "rm $T/shared" >/dev/null 2>&1' EXIT
out=$(sh_user "$T/shared memfd; $T/shared dmabuf")
echo "$out"
expect "the receiver reads the sealed region" "receiver reads: written by the owner" "$out"
expect "it cannot map it for writing" "cannot map for writing: Operation not permitted" "$out"
expect "the buffer comes from the system heap" "exp_name:.system" "$out"
expect "it is counted for the process" "dmabuf_rss: +1048576" "$out"
finish
