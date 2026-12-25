#!/bin/bash
# test.sh - compare the alignment checkers, then run the programs on the device.
cd "$(dirname "$0")" && . ../lib.sh
out=$(./elfalign.py bin/* elfalign.py)
echo "$out"
expect "the two versions of elfalign agree" "^same$" \
    "$([ "$out" = "$(./elfalign.sh bin/* elfalign.py)" ] && echo same)"
expect "a program linked for 4 KB pages is found" "^ +4096  bin/libc-4k: 16 KB pages: NO" "$out"
ls -l bin/hello-* | awk '{ print $5, $9 }'
need_device
for file in namespaces libc libc-glibc mistakes; do push bin/$file; done

# [snippet:directories]
out=$(sh_root "for dir in /data/local/tests/system /data/local/tests/vendor $T; do
        [ \$dir = $T ] || cp $T/namespaces \$dir/
        \$dir/namespaces
        rm \$dir/namespaces
    done")
# [/snippet]
echo "$out"
expect "a vendor program gets the libbinder of the vendor" "^libbinder.so +/vendor/lib64" "$out"
expect "a system program gets the libbinder of the system" "^libbinder.so +/system/lib64" "$out"
expect "a library of the application API is refused" "^libandroid.so +NOT FOUND" "$out"

out=$(sh_user "$T/libc; echo; $T/libc-glibc")
echo "$out"
expect "bionic computes the names of the users of applications" "^getpwuid\(1010123\): u10_a123" "$out"
expect "glibc runs, but knows no user" "^getpwuid\(1000\): unknown" "$out"

out=$(sh_user "for what in double-free heap-overflow string-overflow double-close; do
    $T/mistakes \$what 2>&1; echo \"\$what: status \$?\"; done")
echo "$out"
expect "Scudo stops a double free" "^double-free: status 3" "$out"
expect "Scudo stops after a heap overflow" "^heap-overflow: status 3" "$out"
expect "FORTIFY stops a string overflow" "^FORTIFY: .* prevented 25-byte write into 8-byte" "$out"
expect "fdsan stops a close() by the wrong owner" "^fdsan: attempted to close file descriptor" "$out"
sh_user "rm $T/libc $T/libc-glibc $T/mistakes"
finish
