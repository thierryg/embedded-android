#!/bin/bash
# kernel.sh - prepare a tree in which modules for the kernel of the device can be compiled.
#
# Usage: kernel.sh prepare         fetch and prepare $AA_WORK/gki (80 MB to download)
#        kernel.sh module DIR      compile the module of DIR; the result goes to DIR/bin
#        kernel.sh vm FILE...      boot the GKI in QEMU with these files; ./run is the test
#        kernel.sh release         print the release of the kernel
#
# The full kernel takes 100 GB and Bazel. A module needs much less, and Google publishes it with
# each build of the GKI: the headers, the configuration, and the checksums of the symbols.
# The scripts of the kernel come from the sources, at the commit of the same build. The
# compiler is the Clang of the NDK. For a product, use the DDK (../46-char-driver/aosp).
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/../env.sh"
BUILD=16041044                                       # of kernel/common, on ci.android.com
COMMIT=7db742ad9d16a7d148b90d8d776f0dcf046bd2c0      # its revision of kernel/common
gki=$AA_WORK/gki
ci=https://ci.android.com/builds/submitted/$BUILD/kernel_x86_64/latest/raw
git=https://android.googlesource.com/kernel/common
die() { echo "kernel.sh: $*" >&2; exit 1; }

# retry COMMAND: the server of the sources refuses too many requests in a short time
retry() {
    local wait
    for wait in 5 15 30 60 0; do "$@" && return; sleep $wait; done
    die "failed: $*"
}
artifact() { [ -s "$gki/$1" ] || retry curl -fsSL -o "$gki/$1" "$ci/$1"; }
source_dir() { # one directory of the kernel sources
    [ -e "$gki/tree/$1/.fetched" ] && return
    mkdir -p "$gki/tree/$1"
    retry sh -c 'curl -fsSL "$1" | tar -xz --no-same-owner -C "$2"' sh "$git/+archive/$COMMIT/$1.tar.gz" "$gki/tree/$1"
    touch "$gki/tree/$1/.fetched"
}
source_file() {
    [ -s "$gki/tree/$1" ] ||
        retry sh -c 'curl -fsSL "$1" | base64 -d > "$2"' sh "$git/+/$COMMIT/$1?format=TEXT" "$gki/tree/$1"
}
kmake() { # make, with the compiler of the NDK, and the one of this machine for the scripts
    local bin
    bin=$(realpath "$AA_WORK/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin")
    make -C "$gki/tree" ARCH=x86_64 LLVM="$bin/" LLVM_IAS=1 HOSTCC=gcc HOSTCXX=g++ HOSTLD=ld HOSTAR=ar "$@"
}

prepare() {
    [ -e "$gki/ready" ] && return
    [ -d "$AA_WORK/tools/ndk" ] || "$here/../toolchain.sh"
    mkdir -p "$gki/tree"
    local file dir tree=$gki/tree headers=kernel-headers
    for file in kernel-headers.tar.gz kernel_x86_64_dot_config kernel_x86_64_Module.symvers \
                abi_symbollist.raw bzImage; do artifact $file; done
    # [snippet:prepare]
    # 1. The headers of the build, the generated ones included, and the scripts of the sources.
    tar -xzf "$gki/kernel-headers.tar.gz" -C "$tree" --strip-components=1
    for dir in scripts kernel security/selinux/include arch/x86/tools arch/x86/lib arch/x86/kernel \
               arch/x86/entry tools/objtool tools/build tools/lib tools/include tools/arch \
               tools/scripts; do source_dir $dir; done
    for file in Makefile Kbuild tools/Makefile arch/x86/Makefile include/asm-generic/Kbuild \
                include/uapi/asm-generic/Kbuild arch/x86/include/{,uapi/}asm/Kbuild; do
        source_file $file
    done
    # 2. The configuration, in the form that the makefiles read. Modules in Rust and the type
    #    information (BTF) need tools that this example leaves out.
    cp "$gki/kernel_x86_64_dot_config" "$tree/.config"
    mkdir -p "$tree/include/config"
    sed -nE '/^CONFIG_(RUST|DEBUG_INFO_BTF)/d; s/^(CONFIG_\w+)="?([^"]*)"?$/\1=\2/p' \
        "$tree/.config" > "$tree/include/config/auto.conf"
    # Newer than .config, so that make does not start the configuration again.
    touch "$tree"/include/{config/auto.conf{,.cmd},generated/{autoconf.h,rustc_cfg}}
    : > "$tree/protected_module_names_list"
    # 3. The checksum of every exported symbol: without it, no module of ours could load.
    cp "$gki/kernel_x86_64_Module.symvers" "$tree/Module.symvers"
    # 4. The helper programs: fixdep, modpost, objtool.
    kmake -s -j4 modules_prepare
    # 5. make has written the headers again with the name of our compiler: restore them.
    tar -xzf "$gki/kernel-headers.tar.gz" -C "$tree" --strip-components=1 \
        $headers/include/generated $headers/arch/x86/include/generated
    sed -nE 's/.*"(.*)"/\1/p' "$tree/include/generated/utsrelease.h" | tr -d '\n' \
        > "$tree/include/config/kernel.release"
    touch "$tree"/include/{config/auto.conf{,.cmd},generated/{autoconf.h,rustc_cfg}}
    # [/snippet]
    touch "$gki/ready"
}

module() { # the build writes next to the sources: work on a copy, on the fast disk
    local source work
    source=$(realpath "$1")
    work=$gki/modules/$(basename "$source")
    prepare
    mkdir -p "$work" "$source/bin"
    cp "$source"/Kbuild "$source"/*.[ch] "$work/"
    kmake -s M="$work" W=1 modules 2>&1 | grep -vE "compiler differs|The kernel was built by|You are using|Skipping BTF" >&2 || true
    ls "$work"/*.ko >/dev/null 2>&1 || die "no module was built"
    cp "$work"/*.ko "$source/bin/"
}

vm() { # a virtual machine with the GKI, a static busybox, and the files
    command -v qemu-system-x86_64 busybox cpio >/dev/null || die "needs qemu-system-x86, busybox-static, cpio"
    prepare
    root=$(mktemp -d)
    trap 'rm -rf "$root"' EXIT
    mkdir "$root"/{bin,proc,sys,dev,tmp}
    cp "$(command -v busybox)" "$root/bin/busybox"
    cp "$@" "$root/"
    # The GKI has no devtmpfs: in Android, ueventd creates the files of /dev. Here, mdev does.
    cat > "$root/init" <<'INIT'
#!/bin/busybox sh
/bin/busybox --install -s /bin
export PATH=/bin
mount -t proc p /proc; mount -t sysfs s /sys; mount -t tmpfs d /dev; mdev -s
sh /run; echo "status: $?"
poweroff -f
INIT
    chmod +x "$root/init"
    (cd "$root" && find . | cpio -o -H newc --quiet | gzip) > "$gki/initrd.gz"
    # The serial port of the GKI is off by default: 8250.nr_uarts=1 enables it.
    timeout 60 qemu-system-x86_64 -enable-kvm -cpu host -m 512 -smp 2 -nographic -no-reboot -nic none \
        -kernel "$gki/bzImage" -initrd "$gki/initrd.gz" \
        -append "console=ttyS0 8250.nr_uarts=1 quiet panic=-1" </dev/null |
        tr -d '\r' | sed 's/.*\x1b\[2J//; /SeaBIOS/d; /iPXE/d; /^Press Ctrl-B/d; /Booting from ROM/d; /^ *$/d'
}

case ${1:-} in
prepare) prepare ;;
module)  shift; module "$@" ;;
vm)      shift; vm "$@" ;;
release) cat "$gki/tree/include/config/kernel.release"; echo ;;
*)       sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac
