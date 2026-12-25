#!/bin/bash
# lab.sh - confine the same daemon with six security modules, each in a virtual machine.
#
# Usage: lab.sh --fetch        download the kernel of a distribution (17 MB) that contains
#                              all the modules, and unpack it into $AA_WORK/lsmlab
#        lab.sh [MODULE...]    boot once per module and print the results side by side
#        lab.sh --log MODULE   print the last refusals that the kernel logged
#        lab.sh --boot ORDER   print the active modules for a kernel started with lsm=ORDER
#        lab.sh --gate         run ../bpf/gate.c, two BPF programs attached to one cgroup
#
# MODULE is none, selinux, apparmor, smack, tomoyo or landlock. The kernel of Android contains
# only SELinux and Landlock; this one has them all. Nothing runs as root on this machine and
# no policy is loaded into its kernel: QEMU boots a kernel, a static busybox and the daemon.
# Needs qemu-system-x86_64, busybox (static), cpio, gcc, clang, apparmor_parser and checkpolicy.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/../../env.sh"
lab=$AA_WORK/lsmlab
kernel=$lab/vmlinuz
version=7.0.0-57
deb=linux-image-unsigned-$version-generic_$version.57_amd64.deb
url=https://snapshot.ubuntu.com/ubuntu/20261224T000000Z/pool/main/l/linux/$deb
sum=7e7a79c51a719c8639dcd4570978aa36f2e77712d3ba9095a10db313faa4694f
modules=(none selinux apparmor smack tomoyo landlock)

# checkpolicy is a package of the distributions; the build of chapter 41 makes one from AOSP.
checkpolicy=$(command -v checkpolicy || ls "$AA_WORK"/build/*/checkpolicy/checkpolicy 2>/dev/null | head -1 || true)

fetch() {
    [ -s "$kernel" ] && return
    mkdir -p "$lab"
    curl -fsSL -o "$lab/kernel.deb" "$url"
    echo "$sum  $lab/kernel.deb" | sha256sum -c --quiet
    dpkg-deb --fsys-tarfile "$lab/kernel.deb" | tar -xO "./boot/vmlinuz-$version-generic" > "$kernel.part"
    mv "$kernel.part" "$kernel"
}

# The missing tools, one per line: empty if the laboratory can run.
missing() {
    [ -s "$kernel" ] || echo "kernel (lab.sh --fetch)"
    [ -w /dev/kvm ] || echo /dev/kvm
    [ -n "$checkpolicy" ] || echo checkpolicy
    for tool in qemu-system-x86_64 busybox cpio gcc clang apparmor_parser; do
        command -v $tool >/dev/null || [ -x "/usr/sbin/$tool" ] || echo $tool
    done
}

# [snippet:policies]
# Compile the two policies that the kernel wants in a binary form, without loading them.
compile_policies() {
    cat "$here"/selinux.{head,opald,tail} > "$root/policy/selinux.conf"
    "$checkpolicy" -U allow -o "$root/policy/selinux.bin" "$root/policy/selinux.conf" >/dev/null
    PATH=$PATH:/usr/sbin apparmor_parser --skip-kernel-load --skip-cache \
        --policy-features /etc/apparmor.d/abi/3.0 -o "$root/policy/apparmor.bin" "$here/apparmor.opald"
    cp "$here/smack.opald" "$here/tomoyo.opald" "$root/policy/"
}
# [/snippet]

# The file system of the virtual machine: an initramfs with busybox and the daemon.
make_initramfs() {
    root=$lab/root
    mkdir -p "$root"/{bin,sbin,etc,proc,sys,dev,policy,var/opal}
    cp "$(command -v busybox)" "$root/bin/busybox"
    for name in sh sleep mount cat echo grep ip dd sed dmesg tail printf poweroff; do
        ln -sf busybox "$root/bin/$name"
    done
    gcc -static -O2 -Wall -Wextra -o "$root/sbin/opald" "$here/opald.c"
    gcc -static -O2 -Wall -Wextra -o "$root/sbin/setx" "$here/setx.c"
    gcc -static -O2 -Wall -Wextra -o "$root/sbin/gate" "$here/../bpf/gate.c"
    clang --target=bpf -O2 -Wall -Wextra -c -o "$root/policy/gate.bpf.o" "$here/../bpf/gate.bpf.c"
    printf 'int main(void) { return 0; }\n' | gcc -static -x c -o "$root/sbin/start" -
    cp "$root/sbin/start" "$root/sbin/tomoyo-init"
    echo "port=8080" > "$root/etc/opal.conf"
    echo "key" > "$root/etc/secret"
    echo 0 > "$root/var/opal/state"
    install -m 755 "$here/guest-init" "$root/init"
    compile_policies
    (cd "$root" && find . | cpio -o -H newc -R 0:0 --quiet) | gzip -1 > "$lab/initramfs.gz"
}

# boot MODULE [ORDER]: start the machine and print the lines that begin with @
boot() {
    local order=${2:-landlock,$1}
    case $1 in
    none) order=${2:-landlock} ;;
    gate) order=landlock,bpf ;;
    landlock) order="landlock audit=1" ;;     # Landlock logs only when audit is on
    esac
    timeout 60 qemu-system-x86_64 -accel kvm -cpu host -m 256 -nodefaults -no-user-config -display none \
        -serial stdio -no-reboot -nic none -kernel "$kernel" -initrd "$lab/initramfs.gz" \
        -append "console=ttyS0 quiet panic=-1 lsm=$order opal.lsm=$1 TOMOYO_trigger=/sbin/start" \
        </dev/null 2>/dev/null | tr -d '\r' | grep -a '^@' || true
}

case ${1:-} in
-h|--help) sed -n '2,/^set/{/^set/d;s/^# \{0,1\}//;p}' "$0"; exit ;;
--fetch) fetch; exit ;;
--missing) missing; exit ;;
esac
lack=$(missing)
[ -z "$lack" ] || { echo "lab.sh: missing: $(tr '\n' ' ' <<<"$lack")" >&2; exit 2; }
make_initramfs
case ${1:-} in
--log) boot "$2" | sed -n 's/^@log //p'; exit ;;
--gate) boot gate | sed -n '/^@@lsm/d;s/^@@//p'; exit ;;
--boot) boot none "$2" | sed -n 's/^@@lsm //p'; exit ;;
esac
[ $# -gt 0 ] && modules=("$@")
for module in "${modules[@]}"; do boot "$module" > "$lab/$module.out"; done
printf '%-24s' operation
printf '%-10s' "${modules[@]}"
echo
sed -n '/^@@lsm/d;s/^@@//p' "$lab/${modules[0]}.out" | cut -c1-28 | sed 's/ *$//' | while read -r name; do
    printf '%-24s' "$name"
    for module in "${modules[@]}"; do
        case $(grep -a -F -- "@@$name" "$lab/$module.out") in
        *allowed) printf '%-10s' yes ;;
        *"Permission denied") printf '%-10s' EACCES ;;
        *"Operation not permitted") printf '%-10s' EPERM ;;
        *) printf '%-10s' '?' ;;
        esac
    done
    echo
done
