#!/bin/bash
# test.sh - read the license notices of the running device with both programs.
cd "$(dirname "$0")" && . ../lib.sh
need_device
mkdir -p bin
for p in system system_ext product vendor; do
    adb exec-out cat /$p/etc/NOTICE.xml.gz </dev/null > bin/$p.xml.gz
done
files="bin/system.xml.gz bin/system_ext.xml.gz bin/product.xml.gz bin/vendor.xml.gz"
./notice.py $files | tee bin/count.txt
expect "most files of /system are under Apache 2.0" "^ +system +[0-9]+ +[0-9]{4} " "$(cat bin/count.txt)"
if ./notice.sh $files | diff - bin/count.txt; then ok "notice.sh counts the same files"
else ko "notice.sh differs"; fi
./notice.py -l GPL-2.0 bin/system.xml.gz > bin/gpl.txt
expect "iptables is under the GPL" "^/system/bin/iptables iptables" "$(cat bin/gpl.txt)"
for license in GPL-2.0 LGPL MPL; do
    if diff <(./notice.sh -l $license $files) <(./notice.py -l $license $files); then ok "same list for $license"
    else ko "the lists for $license differ"; fi
done
finish
