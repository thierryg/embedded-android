#!/bin/bash
# test.sh - read an APK with both programs, compare with the tools of the SDK, then damage it.
cd "$(dirname "$0")" && . ../lib.sh
apk=bin/journal.apk

for command in zip sign manifest; do
    ./apk.py $command $apk > bin/$command.txt
    if ./apk.sh $command $apk | diff - bin/$command.txt; then ok "apk.sh $command = apk.py $command"
    else ko "apk.sh $command differs"; fi
done
cat bin/zip.txt bin/sign.txt
expect "the digest of the content is right" "content      matches" "$(cat bin/sign.txt)"
count=$(LD_LIBRARY_PATH=$AA_WORK/tools/lib64 "$AA_WORK/tools/bin/aapt2" dump xmltree --file AndroidManifest.xml $apk |
        grep -c 'E: ')
expect "aapt2 finds the same number of elements" "^$count$" "$(grep -c '^ *<[^/]' bin/manifest.txt)"

# One byte of the DEX file changes: the schemes v2 and v3 cover the whole file.
offset=$(awk '$5 == "classes.dex" {print $1}' bin/zip.txt)
cp $apk bin/damaged.apk
printf '\xff' | dd of=bin/damaged.apk bs=1 seek=$((offset + 100)) conv=notrunc status=none
expect "a changed byte is seen" "DIFFERS" "$(./apk.py sign bin/damaged.apk)"
expect "the bash version sees it too" "DIFFERS" "$(./apk.sh sign bin/damaged.apk)"

need_device
out=$(install_apk bin/damaged.apk)
echo "$out"
expect "Android refuses the damaged package" "INSTALL_PARSE_FAILED_NO_CERTIFICATES" "$out"
sh_user "rm -f $T/damaged.apk"
finish
