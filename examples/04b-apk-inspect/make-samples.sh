#!/bin/bash
# make-samples.sh - build the packages that the parser reads, into bin/.
#
#   sample.apk         schemes v1, v2, v3, and v3.1 with a rotated key, and a source stamp
#   sample.apk.idsig   its signature v4
#   hybrid.apk         schemes v3 and v3.2: a classical key and a post-quantum key (ML-DSA)
#   compact.apk        the same resources with compact and sparse entries
#   *.lineage          the history of the keys, as apksigner stores it
#
# Rotation for recent versions and v3.2 need an apksigner newer than the one of Linux
# distributions: the script takes the one of the build of Android that the book uses, inside
# otatools.zip on ci.android.com (a few megabytes of a large archive).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
if [ "${1:-}" = --inside ]; then AA_WORK=$2; else . "$here/../env.sh"; fi
tools=$AA_WORK/tools
work=$AA_WORK/build/04b-apk-inspect
jar=$tools/sdk/public/android.jar
abi=x86_64

# ---- outside of the container: fetch apksigner, copy the sources, run this script inside
if [ "${1:-}" != --inside ]; then
    if [ ! -s "$tools/apksigner/framework/apksigner.jar" ]; then
        url=https://ci.android.com/builds/submitted/$CF_BUILD/$CF_TARGET/latest/raw/otatools.zip
        "$here/../44-ota/remote-zip.sh" get "$url" "$tools/apksigner" \
            '^(framework/apksigner.jar|lib64/libconscrypt_openjdk_jni.so)$'
    fi
    mkdir -p "$work" "$here/bin"
    rm -rf "$work/src" "$work/out"
    mkdir "$work/src" "$work/out"
    cp -r "$here/make-samples.sh" "$here/sample" "$work/src/"
    (cd "$work/src" && "$here/../container.sh" bash make-samples.sh --inside "$AA_WORK")
    cp "$work"/out/* "$here/bin/"
    exit
fi

out=$work/out
aapt2() { LD_LIBRARY_PATH=$tools/lib64 "$tools/bin/aapt2" "$@"; }
sdk_apksigner() {
    java -Djava.library.path="$tools/apksigner/lib64" -jar "$tools/apksigner/framework/apksigner.jar" "$@"
}
tmp=$work/tmp
rm -rf "$tmp"; mkdir -p "$tmp/gen" "$tmp/classes" "$tmp/dex/lib/$abi"

# ---- the package, without signature
aapt2 compile --dir sample/res -o "$tmp/res.zip"
link() { # link MIN_SDK OPTION...
    sed "s/minSdkVersion=\"26\"/minSdkVersion=\"$1\"/" sample/AndroidManifest.xml > "$tmp/AndroidManifest.xml"
    shift
    aapt2 link -I "$jar" --manifest "$tmp/AndroidManifest.xml" --java "$tmp/gen" \
        --output-text-symbols "$out/R.txt" "$@" "$tmp/res.zip"
}
link 26 -o "$tmp/sample.apk"
link 35 --enable-compact-entries --enable-sparse-encoding -o "$tmp/compact.apk"
javac -nowarn -source 17 -target 17 -Xlint:-options -cp "$jar" -d "$tmp/classes" sample/src/MainActivity.java \
    "$tmp/gen/org/example/sample/R.java"
java -cp "$tools/r8.jar" com.android.tools.r8.D8 --release --min-api 26 --lib "$jar" --output "$tmp/dex" \
    $(find "$tmp/classes" -name '*.class')
"$tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/clang" --target=$abi-linux-android26 -O2 -shared -fPIC \
    -Wl,-z,max-page-size=16384 -s -o "$tmp/dex/lib/$abi/libsample.so" sample/jni/sample.c
(cd "$tmp/dex" && zip -q -X ../sample.apk classes.dex && zip -q -X -0 ../sample.apk lib/$abi/libsample.so)
LD_LIBRARY_PATH=$tools/lib64 "$tools/bin/zipalign" -P 16 -f 4 "$tmp/sample.apk" "$tmp/aligned.apk"

# ---- the keys. Ages of the keys: k0, then k1 for the rotation; c1 and pq1 for the hybrid scheme
cd "$tmp"
key() { # key NAME ALGORITHM [OPTION]: NAME.pk8 (private) and NAME.x509.pem (certificate)
    openssl req -x509 -newkey "$2" ${3:+-pkeyopt "$3"} -nodes -keyout "$1.pem" -out "$1.x509.pem" \
        -days 10000 -subj "/CN=$1 of the examples" 2>/dev/null
    openssl pkcs8 -topk8 -nocrypt -outform DER -in "$1.pem" -out "$1.pk8"
}
use() { echo --key "$1.pk8" --cert "$1.x509.pem"; }
key k0 ec ec_paramgen_curve:P-256
key k1 ec ec_paramgen_curve:P-256
key stamp rsa:2048
key c1 ec ec_paramgen_curve:P-256
key pq1 ml-dsa-65

# [snippet:rotate]
# ---- k0 certifies k1; the old version of Android see k0, the recent ones see k1
sdk_apksigner rotate --out rotation.lineage --old-signer $(use k0) --new-signer $(use k1)
sdk_apksigner sign --v1-signing-enabled true --lineage rotation.lineage \
    $(use k0) --next-signer $(use k1) --stamp-signer $(use stamp) \
    --out "$out/sample.apk" aligned.apk
# ---- k0 certifies both keys of the hybrid scheme, and may come back (rollback)
for new in c1 pq1; do
    sdk_apksigner rotate --out $new.lineage --old-signer $(use k0) --set-rollback true \
        --new-signer $(use $new)
done
sdk_apksigner sign $(use k0) \
    --next-signer --hybrid-signer-role classical $(use c1) --signer-lineage c1.lineage \
    --next-signer --hybrid-signer-role pqc $(use pq1) --signer-lineage pq1.lineage \
    --out "$out/hybrid.apk" --v4-signing-enabled false aligned.apk
# [/snippet]
cp compact.apk rotation.lineage "$out/"
sdk_apksigner verify --min-sdk-version 26 -v --v4-signature-file "$out/sample.apk.idsig" "$out/sample.apk" > "$out/verify.txt"
sdk_apksigner verify -v "$out/hybrid.apk" > "$out/verify-hybrid.txt"
