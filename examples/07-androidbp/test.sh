#!/bin/bash
# test.sh - format and syntax of the Android.bp files, analysis by Soong, conversion, C++ sources
cd "$(dirname "$0")" || exit 1
. ../lib.sh
tools=$AA_WORK/tools
opal=aosp/vendor/example/opal

if [ -x "$tools/bin/bpfmt" ]; then
    expect "bpfmt: the files are already formatted" '^$' \
        "$(find aosp -name Android.bp -exec "$tools/bin/bpfmt" -d {} + 2>&1)"
else
    echo "skip bpfmt (check/run.sh --fetch)"
fi

if [ -d "$tools/go" ]; then
    report=$(check/run.sh 2>&1)
    installed() { expect "Soong installs $2" "^$1 +[^ ]+ +$2\$" "$report"; }
    installed cc_binary vendor/bin/hw/opald
    installed cc_library vendor/lib64/libopal.so
    installed rust_binary system_ext/bin/opalctl
    installed android_app system_ext/priv-app/OpalSettings/OpalSettings.apk
    installed runtime_resource_overlay product/overlay/OpalSettingsOverlay.apk
    installed apex vendor/apex/org.example.opal.hal.apex
    installed vintf_fragment vendor/etc/vintf/manifest/opald.xml
    installed prebuilt_etc vendor/etc/opal/opal.conf
    mk=$(check/run.sh androidmk $opal/legacy/Android.mk)
    expect "androidmk converts the three modules" '^3$' "$(grep -cE '^(cc_binary|android_app|prebuilt_etc) \{' <<<"$mk")"
    expect "androidmk marks what it cannot convert" 'unsupported conditional' "$mk"
else
    echo "skip the analysis by Soong (check/run.sh --fetch)"
fi

expect "genrule: the tool writes JSON" '"max_level": 200' "$(python3 $opal/etc/schema2json.py $opal/etc/led.schema)"
expect "schema2json.py and schema2json.sh agree" '^same$' \
    "$(cmp <(python3 $opal/etc/schema2json.py $opal/etc/led.schema) <($opal/etc/schema2json.sh $opal/etc/led.schema) && echo same)"

# The headers of libbinder_ndk for the platform are not in the NDK: a copy comes with 19-aidl-service.
if [ -x "$tools/bin/aidl" ] && [ -d "$tools/ndk" ] && [ -d "$tools/binder-ndk" ]; then
    W=$(mktemp -d)
    trap 'rm -r "$W"' EXIT
    (cd $opal/aidl && "$tools/bin/aidl" --lang=ndk --structured --stability vintf --min_sdk_version 35 \
        -I . -o "$W" -h "$W" org/example/opal/ILed.aidl)
    log=$("$tools"/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/clang++ --target=x86_64-linux-android35 \
        -std=c++20 -Wall -Wextra -fsyntax-only -I "$W" -I $opal/native/include \
        -isystem "$tools/binder-ndk/include_cpp" -isystem "$tools/binder-ndk/include_platform" \
        $opal/native/opal.cpp $opal/native/opald.cpp 2>&1)
    expect "the sources of the daemon compile" '^$' "$log"
    expect "the frozen version is the current interface" '^$' \
        "$(diff -r $opal/aidl/aidl_api/org.example.opal/{1,current} -x .hash)"
fi
finish
