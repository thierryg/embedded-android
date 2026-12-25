#!/bin/bash
# test.sh - cut the power of a test volume and check which files are complete.
. ../lib.sh
need_device
trap 'sh_root "rm -f $T/update $T/powercut.sh"' EXIT
push bin/update
push powercut.sh
out=$(sh_root "$T/powercut.sh 2>&1")
echo "$out"
# The state after the restart, for a method and a kind of cut.
state() { awk -v m="$1" -v c="$2" '$1 == m && $2 == c { $1 = $2 = ""; print }' <<<"$out"; }
expect "a cut at once leaves the old file" 'speed=1' "$(state rename-sync nosync)"
expect "O_TRUNC without fsync: no content" 'NO CONTENT, 8000' "$(state truncate checkpoint)"
expect "rename without fsync: no content" 'NO CONTENT, 8000' "$(state rename checkpoint)"
expect "fsync, then rename: the new file" 'speed=2, 8000' "$(state rename-sync checkpoint)"
expect "records without fsync are lost" ' 0 records' "$(state append nosync)"
expect "records with fsync are all there" ' 100 records' "$(state append-sync nosync)"
expect "a small file is in the inode" 'truncate +checkpoint +speed=2, 100' \
    "$(sh_root "$T/powercut.sh 100 2>&1")"
expect "nothing remains" '^0$' "$(sh_root "mount | grep -c powercut; ls -d $T/powercut.d 2>/dev/null")"
finish
