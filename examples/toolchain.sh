#!/bin/bash
# toolchain.sh - fetch the compilers and libraries of the examples from AOSP itself.
#
# Usage: toolchain.sh            fetch what is missing (2 GB on disk) into $AA_WORK/tools
#        toolchain.sh --check    say what is present
#
# Everything comes from public servers of the open source projects, at fixed revisions:
#   ndk/       the NDK r29, as built by ci.android.com
#   sdk/       android.jar for the public, system and module APIs of level 37.2, aidl, aapt2
#   r8.jar     the compilers D8 and R8         kotlinc/   the compiler of Kotlin
#   platform.p12   the test key of the platform, public, which signs the system of the virtual
#                  device: an application signed with it receives the "signature" permissions
# aidl, aapt2 and javac run in the container of examples/Dockerfile or on this machine.
set -euo pipefail
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/env.sh"
NDK_BUILD=14931843
SDK_REV=a4fe57362cba2d33571a7ade0d96d84ba6d5f6b7     # platform/prebuilts/sdk
R8_REV=7966fc3f199dd167c1a7acc9ea5fa62241e58b7a      # platform/prebuilts/r8
BT_REV=e140418eb4753f83275e36ab4490d4724dea3e0e      # platform/prebuilts/build-tools
KEY_REV=refs/heads/main                                   # platform/build
KOTLIN=2.5.0
t=$AA_WORK/tools
git=https://android.googlesource.com/platform/prebuilts

if [ "${1:-}" = --check ]; then
    for f in ndk/source.properties sdk/public/android.jar sdk/module-lib/android.jar bin/aidl r8.jar kotlinc/bin/kotlinc; do
        [ -e "$t/$f" ] && echo "present  $f" || echo "MISSING  $f"
    done
    exit
fi
mkdir -p "$t/bin" "$t/sdk"

# dir REPOSITORY REVISION PATH TARGET: one directory of a git repository, without its history
dir() {
    [ -d "$4" ] && return
    mkdir -p "$4.part"
    curl -fsSL "$git/$1/+archive/$2/$3.tar.gz" | tar -xz -C "$4.part"
    mv "$4.part" "$4"
}
# file REPOSITORY REVISION PATH TARGET: one file (gitiles sends it in base64)
file() {
    [ -s "$4" ] && return
    curl -fsSL "$git/$1/+/$2/$3?format=TEXT" | base64 -d > "$4.part"
    mv "$4.part" "$4"
}
# extract ZIP DIRECTORY: into a new directory, since an interrupted run may have left a part of it
extract() {
    rm -rf "$2"
    mkdir -p "$2"
    # Without the harmless messages about the permissions of symbolic links, which Linux does not have
    unzip -q "$1" -d "$2" 2> >(grep -v lchmod >&2)
}
ndk() {
    [ -d "$t/ndk" ] && return
    curl -fsSL -o "$t/ndk.zip" "https://ci.android.com/builds/submitted/$NDK_BUILD/linux/latest/raw/android-ndk-$NDK_BUILD-linux-x86_64.zip"
    extract "$t/ndk.zip" "$t/ndk.part"
    mv "$t"/ndk.part/android-ndk-* "$t/ndk"
    rm -r "$t/ndk.zip" "$t/ndk.part"
}
kotlin() {
    [ -d "$t/kotlinc" ] && return
    curl -fsSL -o "$t/kotlin.zip" \
        "https://github.com/JetBrains/kotlin/releases/download/v$KOTLIN/kotlin-compiler-$KOTLIN.zip"
    extract "$t/kotlin.zip" "$t/kotlin.part"
    mv "$t/kotlin.part/kotlinc" "$t/kotlinc"
    rm -r "$t/kotlin.zip" "$t/kotlin.part"
}
# The key comes as PKCS#8 and X.509; apksigner reads both from one PKCS#12 file.
platform_key() {
    [ -s "$t/platform.p12" ] && return
    local d=$t/platform.part name
    mkdir -p "$d"
    for name in platform.pk8 platform.x509.pem; do
        curl -fsSL "https://android.googlesource.com/platform/build/+/$KEY_REV/target/product/security/$name?format=TEXT" |
            base64 -d > "$d/$name"
    done
    openssl pkcs8 -inform DER -nocrypt -in "$d/platform.pk8" -out "$d/key.pem"
    openssl pkcs12 -export -name platform -passout pass:android -inkey "$d/key.pem" -in "$d/platform.x509.pem" -out "$t/platform.p12"
    rm "$d"/platform.pk8 "$d"/platform.x509.pem "$d/key.pem"
    rmdir "$d"
}
jobs=()
bg() { "$@" & jobs+=($!); }
bg ndk
bg kotlin
bg platform_key
for api in public system module-lib; do bg dir sdk $SDK_REV 37.2/$api "$t/sdk/$api"; done
bg file r8 $R8_REV r8.jar "$t/r8.jar"
for tool in aidl zipalign hidl-gen; do bg file build-tools $BT_REV linux-x86/bin/$tool "$t/bin/$tool"; done
bg dir build-tools $BT_REV linux-x86/lib64 "$t/lib64"
for tool in aapt2 dexdump; do bg file sdk $SDK_REV tools/linux/bin/$tool "$t/bin/$tool"; done
failed=0
for job in "${jobs[@]}"; do wait "$job" || failed=1; done
chmod +x "$t"/bin/*
[ $failed = 0 ] || { echo "toolchain.sh: a download failed, run it again" >&2; exit 1; }
echo "The tools are in $t"
