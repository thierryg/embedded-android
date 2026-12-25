#!/bin/bash
# test.sh - compare the two versions of each reader with each other and with the tools of ART:
# dexdump, oatdump and profman; then read a real container.
cd "$(dirname "$0")" && . ../lib.sh
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
both() { # both OPTIONS FILE: the Python and the bash version print the same text
    ./dexread.py $1 "$2" >"$dir/py"
    ./dexread.sh $1 "$2" >"$dir/sh"
    if [ -s "$dir/py" ] && cmp -s "$dir/py" "$dir/sh"; then ok "dexread.py $1 = dexread.sh $1 ($(basename "$2"))"; else ko "$1 $2 differ"; fi
}
for option in -f -l -s -m -c; do both $option bin/sample.apk; done

# dexdump, of ART, as the reference
unzip -q -o bin/sample.apk classes.dex -d "$dir"
"$AA_WORK/tools/bin/dexdump" -f "$dir/classes.dex" >"$dir/dump" 2>/dev/null
same=1
for field in file_size string_ids_size type_ids_size proto_ids_size field_ids_size method_ids_size class_defs_size; do
    ours=$(./dexread.py "$dir/classes.dex" | awk -v f=$field '$1 == f { print $2 }')
    [ "$ours" = "$(awk -v f=$field '$1 == f { print $3 }' "$dir/dump")" ] || { same=0; echo "$field differs"; }
done
[ $same = 1 ] && ok "the sizes are those of dexdump -f" || ko "sizes"
expect "the checksum and the signature are right" "\(ok\).*\(ok\)" "$(./dexread.py -f bin/sample.apk | tr '\n' ' ')"
expect "min() has 4 code units" "min\(II\)I: 2 registers, 4 code units" "$(./dexread.py -c bin/sample.apk)"

# one changed byte is detected
printf 'X' | dd of="$dir/classes.dex" bs=1 seek=1000 conv=notrunc status=none
expect "a modified file is detected" "BAD.*BAD" "$(./dexread.py -f "$dir/classes.dex" | tr '\n' ' ')"

need_device
for jar in am services; do
    adb exec-out cat /system/framework/$jar.jar >"$dir/$jar.jar" </dev/null
done
both -f "$dir/am.jar"
out=$(./dexread.py -f "$dir/services.jar")
grep -E '==|version|string_ids|method_ids|class_defs' <<<"$out"
expect "services.jar is a container (version 041)" "version +041" "$out"
expect "several DEX share its strings" "^1$" "$(awk '/^string_ids/ { print $2 }' <<<"$out" | sort -u | wc -l)"

# the other files of ART, from the device
for f in x86_64/boot.oat x86_64/boot.vdex x86_64/boot.art oat/x86_64/services.odex \
    oat/x86_64/services.vdex oat/x86_64/services.art services.jar.prof; do
    adb exec-out cat /system/framework/$f >"$dir/$(basename $f)" </dev/null
done
unzip -q -o "$dir/services.jar" classes.dex -d "$dir"
./artfile.py "$dir"/{classes.dex,boot.*,services.*} >"$dir/py"
./artfile.sh "$dir"/{classes.dex,boot.*,services.*} >"$dir/sh"
if cmp -s "$dir/py" "$dir/sh"; then ok "artfile.py = artfile.sh (8 files)"; else ko "artfile: the outputs differ"; fi
sed -n '/^services.odex/,$p' "$dir/py"
art=/apex/com.android.art/bin
dump=$(sh_user "$art/oatdump --header-only --oat-file=/system/framework/oat/x86_64/services.odex")
sum=$(sed -n '/^CHECKSUM/{n;s/0x//p;}' <<<"$dump")
expect "the checksum of services.odex is that of oatdump" "checksum $sum, 3 dex" "$(./artfile.py "$dir/services.odex")"
expect "its app image was made for the same oat file" "checksum of the oat $sum" "$(./artfile.py "$dir/services.art")"
crc=$(unzip -v "$dir/services.jar" classes.dex | awk '$8 == "classes.dex" { print $7 }')
expect "its vdex contains the CRC-32 of classes.dex" "$crc $crc $crc" "$(./artfile.py "$dir/services.vdex")"
expect "so does the profile" "services.jar: checksum $crc" "$(./artfile.py "$dir/services.jar.prof")"
version=$(sh_root "$art/profman --dump-only --profile-file=/system/framework/services.jar.prof" |
    sed -n 's/.*ProfileInfo \[\(.*\)\]/\1/p')
expect "profman reads the same version" "^015$" "$version"

push bin/sample.apk
expect "ART runs the sample" "Hello, DEX=7" \
    "$(sh_user "CLASSPATH=$T/sample.apk app_process /system/bin org.example.dex.Sample two word")"
sh_user "rm -f $T/sample.apk"
finish
