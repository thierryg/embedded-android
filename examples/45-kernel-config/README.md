# 45-kernel-config: the kernel configuration that Android requires

`kconfig_check.py` and `kconfig_check.sh` compare a kernel configuration with the files of
`kernel/configs` in AOSP, with the rules of `libvintf`. `get.sh` fetches three sets of files.

    make check
    ./kconfig_check.py bin/config.gz bin/configs/b/android-6.12/android-base.config \
        bin/configs/b/android-6.12/android-base-conditional.xml

Expected on the device of the book (kernel 6.18): three options of the 6.12 list are reported,
because Linux renamed or removed them since. The list for 6.18 is empty: from this kernel on, a
device must use the GKI image itself, and its configuration is no longer checked option by option.
