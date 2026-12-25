#!/bin/bash
# test.sh - build a module for the GKI, load it in a virtual machine and in the device, and
# compare the symbols of the modules with the table of the kernel.
cd "$(dirname "$0")" && . ../lib.sh
gki=$AA_WORK/gki
symvers=$gki/kernel_x86_64_Module.symvers

expect "the module names the kernel of the device" "vermagic: +$(./kernel.sh release) " "$(modinfo bin/hello.ko)"
expect "a symbol outside of the list is refused" 'modpost: "of_find_compatible_node" .* undefined' \
    "$(./kernel.sh module outside 2>&1)"

expect "every symbol of the module has the checksum of the kernel" "ok, 0 CHANGED, 0 MISSING" \
    "$(./kmi.py "$symvers" bin/hello.ko)"
expect "kmi.sh prints the same thing" '^$' "$(diff <(./kmi.py -v "$symvers" bin/hello.ko) <(./kmi.sh -v "$symvers" bin/hello.ko))"
# The same module, checked against a kernel in which one structure and one symbol changed.
sed -E 's/^0x[0-9a-f]+(\tseq_printf\t)/0x12345678\1/; /\tremove_proc_entry\t/d' "$symvers" > bin/other.symvers
out=$(./kmi.py bin/other.symvers bin/hello.ko)
expect "a changed interface is found" "CHANGED +[0-9a-f]{8}  seq_printf" "$out"
expect "a missing symbol is found" "MISSING .*remove_proc_entry" "$out"
expect "kmi.sh finds the same" '^$' "$(diff <(echo "$out") <(./kmi.sh bin/other.symvers bin/hello.ko))"

if [ -w /dev/kvm ] && command -v qemu-system-x86_64 >/dev/null; then
    printf 'insmod /hello.ko && cat /proc/opal_hello && rmmod hello && ls /proc/opal_hello\n' > bin/run
    out=$(./kernel.sh vm bin/hello.ko bin/run)
    expect "it runs in the GKI of a virtual machine" "hello from $(./kernel.sh release), called by cat" "$out"
    expect "it can be unloaded" "/proc/opal_hello: No such file" "$out"
fi

need_device
if [ "$(sh_user uname -r)" = "$(./kernel.sh release)" ]; then
    push bin/hello.ko opal_hello.ko
    out=$(sh_root "insmod $T/opal_hello.ko && cat /proc/opal_hello; rmmod hello; rm $T/opal_hello.ko")
    echo "$out"
    expect "it runs in Android" "hello from .*-android17-.*, called by cat" "$out"
    # Modules of the vendor image, against the table of the GKI.
    for name in system_heap virtio_snd vkms; do
        adb exec-out su root cat /vendor_dlkm/lib/modules/$name.ko </dev/null > bin/$name.ko
    done
    out=$(./kmi.py "$symvers" bin/system_heap.ko bin/virtio_snd.ko bin/vkms.ko)
    echo "$out"
    expect "the vendor modules use the same interface" "virtio_snd.ko: [0-9]+ ok, 0 CHANGED, 0 MISSING" "$out"
fi
finish
