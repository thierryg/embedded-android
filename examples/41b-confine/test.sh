#!/bin/bash
# test.sh - check the example: confine on the device, the report on its security state, and the
# laboratory of security modules in virtual machines of this host.
cd "$(dirname "$0")" && . ../lib.sh
trap 'rm -f "${snapshot:-}"' EXIT

# ---- The laboratory: no Android device needed. ----
lack=$(lsmlab/lab.sh --missing)
if [ -n "$lack" ]; then
    echo "41b-confine: laboratory SKIP, missing: $(tr '\n' ' ' <<<"$lack")"
else
    table=$(lsmlab/lab.sh)
    echo "$table"
    # row TEXT: the results of one operation: none selinux apparmor smack tomoyo landlock
    row() { grep -F "$1" <<<"$table" | cut -c25- | tr -s ' '; }
    expect "every policy lets the daemon read its configuration" "^yes yes yes yes yes yes" "$(row "read the configuration")"
    expect "and write its state" "^yes yes yes yes yes yes" "$(row "write the state")"
    for operation in "read another secret" "write the configuration" "execute a shell" "connect to a TCP port"; do
        expect "every policy refuses: $operation" "^yes EACCES EACCES EACCES EPERM EACCES" "$(row "$operation")"
    done
    expect "TOMOYO does not control signals" "^yes EACCES EACCES EACCES yes EPERM" "$(row "signal process 1")"
    gate=$(lsmlab/lab.sh --gate)
    echo "$gate"
    expect "BPF: nothing changes outside the group" "outside.*execve: yes.*443: yes.*80: yes" "$gate"
    expect "BPF: the group may connect to port 443 only" \
        "in the group.*execve: Operation not permitted.*443: yes.*80: Operation not permitted" "$gate"
fi
need_device

# ---- confine ----
push bin/confine
root=$(sh_root "timeout 60 $T/confine $T/opal.d")
echo "$root"
# cell REPORT OPERATION COLUMN: one result of the matrix (names take 30 columns, results 11)
cell() { grep -F -- "$2" <<<"$1" | cut -c$((31 + 11 * $3))-$((41 + 11 * $3)) | tr -d ' '; }
expect "cgroup: 64 MB are too much" "^killed$" "$(cell "$root" "use 64 MB" 1)"
expect "namespaces: no active interface" "^none$" "$(cell "$root" "see an active" 2)"
expect "namespaces: /data/system is hidden" "^ENOENT$" "$(cell "$root" "read packages.xml" 2)"
expect "privileges: no more chroot()" "^yes EPERM$" "$(cell "$root" "chroot()" 2) $(cell "$root" "chroot()" 3)"
expect "Landlock: no other file" "^yes EACCES$" "$(cell "$root" "/system/etc/hosts" 3) $(cell "$root" "/system/etc/hosts" 4)"
expect "seccomp: no more io_uring" "^yes EPERM$" "$(cell "$root" "io_uring" 4) $(cell "$root" "io_uring" 5)"
expect "no user namespace in this kernel" "^EINVAL$" "$(cell "$root" "user namespace" 0)"
expect "the program still does its work" "^yes yes$" \
    "$(cell "$root" "read its configuration" 5) $(cell "$root" "write its state" 5)"
expect "nothing is left of the cgroup" "^gone$" \
    "$(sh_root "[ -e /sys/fs/cgroup/system/opal_confine ] || echo gone")"
shell=$(sh_user "timeout 60 $T/confine $T/opal.s")
echo "$shell"
expect "Landlock and seccomp work without root" "^yes EACCES EPERM$" \
    "$(cell "$shell" "/system/bin/true" 0) $(cell "$shell" "/system/bin/true" 2) $(cell "$shell" "/system/bin/true" 3)"

# ---- The BPF program: the GKI loads it, but cannot attach it. ----
if [ "$(sh_root "zcat /proc/config.gz | grep -c '^CONFIG_FUNCTION_TRACER=y'")" = 0 ]; then
    push bin/gate; push bin/gate.bpf.o
    gate=$(sh_root "timeout 30 $T/gate $T/gate.bpf.o 2>&1")
    echo "$gate"
    expect "without CONFIG_FUNCTION_TRACER, a BPF LSM program is loaded, not attached" \
        "load: yes, attach: (Device or resource busy|Unknown error 524)" "$gate"
fi
sh_user "rm -f $T/confine $T/gate $T/gate.bpf.o"

# ---- secstate: the two versions read the same snapshot. ----
snapshot=$(mktemp)
python=$(./secstate.py --save "$snapshot")
echo "$python"
[ "$python" = "$(./secstate.sh "$snapshot")" ] && ok "secstate.sh prints the same report" || ko "secstate.sh differs from secstate.py"
expect "SELinux and Landlock are active" "active: .*landlock.*selinux" "$python"
expect "SELinux is enforcing" "SELinux: enforcing" "$python"
expect "no user namespace, no PID namespace" "not in the kernel: .*pid.*user" "$python"
expect "each application has a cgroup" "^apps +[1-9][0-9]* users, [1-9][0-9]* groups" "$python"
finish
