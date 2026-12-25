#!/bin/bash
# test.sh - check the generator of stubs, then run the programs linked with the stubs.
cd "$(dirname "$0")" && . ../lib.sh
out=$AA_WORK/build/10c-ndkstub
mkdir -p "$out"
nb=$AA_WORK/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin
gen=$AA_WORK/aosp/build/soong/cc # sources of AOSP, if they are here

# 1. The two generators, and the official one when its source is present.
same=0
for map in liblog.map.txt libopal.map.txt; do
    for options in "--api 24 --arch arm64" "--api 35 --arch x86_64 --systemapi" "--api current --llndk" \
        "--api Tiramisu --arch riscv64 --apex" "--api 37 --arch arm --llndk --no-ndk"; do
        a=$(python3 mapstub.py $options $map "$out/a") b=$(./mapstub.sh $options $map "$out/b")
        [ "$a" = "$b" ] && for f in c map list; do cmp -s "$out/a.$f" "$out/b.$f" || break; done && same=$((same + 1))
    done
done
expect "mapstub.py and mapstub.sh write the same files (10 cases)" '^10$' "$same"
if [ -f "$gen/ndkstubgen/__init__.py" ]; then
    echo '{}' > "$out/api.json"
    PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$gen" python3 "$gen/ndkstubgen/__init__.py" --api 35 --arch arm64 \
        --systemapi --api-map "$out/api.json" liblog.map.txt "$out/r.c" "$out/r.map" "$out/r.list"
    python3 mapstub.py --api 35 --arch arm64 --systemapi liblog.map.txt "$out/a" >/dev/null
    cmp "$out/r.c" "$out/a.c" && cmp "$out/r.map" "$out/a.map" && cmp "$out/r.list" "$out/a.list" &&
        ok "identical to the output of ndkstubgen of AOSP" || ko "different from ndkstubgen"
else
    echo "skip the comparison with ndkstubgen: no sources of AOSP in $AA_WORK/aosp"
fi
printf 'X {\n  foo*;\n};\n' > "$out/bad.map.txt"
expect "an error names the line" "bad.map.txt:2: not a symbol" "$(python3 mapstub.py "$out/bad.map.txt" "$out/a" 2>&1)"
expect "the same error in bash" "bad.map.txt:2: not a symbol" "$(./mapstub.sh "$out/bad.map.txt" "$out/b" 2>&1)"

# 2. What the linker says.
err=$("$nb/clang" --target=x86_64-linux-android35 -o "$out/logtail" logtail.c -llog 2>&1)
expect "with the NDK alone, logtail does not link" "undefined symbol: android_logger_list_open" "$err"
err=$("$nb/clang" -Werror=unguarded-availability -D__ANDROID_UNAVAILABLE_SYMBOLS_ARE_WEAK__ -fsyntax-only \
    --target=x86_64-linux-android33 client.c 2>&1)
expect "on level 33, opal_blink() needs a guard" "'opal_blink' is only available on Android 34" "$err"
syms=$("$nb/llvm-readelf" --dyn-syms bin/stub/libopal.so)
expect "the partner does not see opal_calibrate()" '^0$' "$(grep -cE 'opal_(calibrate|self_test|secret)' <<<"$syms")"
syms=$("$nb/llvm-readelf" --dyn-syms bin/libopal.so)
expect "the real library hides opal_secret()" '^0$' "$(grep -c opal_secret <<<"$syms")"

# 3. On the device: the program meets the real library.
need_device
for f in bin/logtail bin/client bin/libopal.so; do push $f; done
sh_user "log -t opalstub 'hello from the stub'"
log=$(sh_user "$T/logtail 300 2>/dev/null")
expect "logtail reads the log" 'I/opalstub\([0-9]+\): hello from the stub' "$log"
run=$(sh_user "LD_LIBRARY_PATH=$T $T/client")
echo "$run"
expect "client finds the real library" 'libopal 35, period 250 ms' "$run"
expect "client calls the function of level 35" 'dim 47% gives 40%' "$run"
expect "without the library, it does not start" 'library "libopal.so" not found' "$(sh_user "$T/client 2>&1")"
push bin/stub/libopal.so libopal.so
expect "a stub on the device loads, and does nothing" 'period 0 ms' "$(sh_user "LD_LIBRARY_PATH=$T $T/client")"
sh_user "rm -f $T/logtail $T/client $T/libopal.so"
finish
