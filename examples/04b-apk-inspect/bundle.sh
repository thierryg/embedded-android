#!/bin/bash
# bundle.sh - make an App Bundle by hand, then the APKs that a store derives from it, into bin/.
#
#   sample.aab         base module and one feature module, "extra"
#   sample.apks        the output of bundletool: one ZIP archive with all the splits
#   splits/            the splits for one device, x86_64 in French
#
# bundletool (32 MB) comes from its releases on GitHub. The other tools are those of ../app.mk.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
if [ "${1:-}" = --inside ]; then AA_WORK=$2; else . "$here/../env.sh"; fi
VERSION=1.18.3
tools=$AA_WORK/tools
work=$AA_WORK/build/04b-bundle
jar=$tools/sdk/public/android.jar

# ---- outside of the container: fetch bundletool, copy the sources, run this script inside
if [ "${1:-}" != --inside ]; then
    if [ ! -s "$tools/bundletool.jar" ]; then
        curl -fsSL -o "$tools/bundletool.part" \
            "https://github.com/google/bundletool/releases/download/$VERSION/bundletool-all-$VERSION.jar"
        mv "$tools/bundletool.part" "$tools/bundletool.jar"
    fi
    mkdir -p "$work" "$here/bin"
    rm -rf "$work/src" "$work/out"
    mkdir "$work/src" "$work/out"
    cp -r "$here/bundle.sh" "$here/sample" "$here/extra" "$here/bin/sample.apk" "$work/src/"
    (cd "$work/src" && "$here/../container.sh" bash bundle.sh --inside "$AA_WORK")
    rm -rf "$here/bin/splits"
    cp -r "$work"/out/* "$here/bin/"
    exit
fi

out=$work/out
aapt2() { LD_LIBRARY_PATH=$tools/lib64 "$tools/bin/aapt2" "$@"; }
compile() { javac -nowarn -source 17 -target 17 -Xlint:-options "$@"; }
bundletool() { java -jar "$tools/bundletool.jar" "$@"; }
d8() { java -cp "$tools/r8.jar" com.android.tools.r8.D8 --release --min-api 26 --lib "$jar" "$@"; }
tmp=$work/tmp
rm -rf "$tmp"; mkdir -p "$tmp"/{base,extra,classes,stage}

# [snippet:bundle]
# ---- the base module: the same link as for an APK, but the resources stay in protocol buffers
aapt2 compile --dir sample/res -o "$tmp/res.zip"
aapt2 link --proto-format -I "$jar" --manifest sample/AndroidManifest.xml \
    -o "$tmp/base.pb.apk" "$tmp/res.zip"
unzip -q "$tmp/base.pb.apk" -d "$tmp/base"
unzip -q sample.apk classes.dex 'lib/*' -d "$tmp/base"
# ---- the feature module: linked against the base, with another package number for its resources
aapt2 link --proto-format -I "$jar" -I sample.apk --package-id 0x80 --allow-reserved-package-id \
    --manifest extra/AndroidManifest.xml -o "$tmp/extra.pb.apk"
unzip -q "$tmp/extra.pb.apk" -d "$tmp/extra"
compile -cp "$jar" -d "$tmp/classes" extra/src/*.java
d8 --output "$tmp/extra" "$tmp"/classes/org/example/sample/extra/*.class
# ---- the directories of a module are not those of an APK
for module in base extra; do
    mkdir "$tmp/$module/manifest" "$tmp/$module/dex"
    mv "$tmp/$module/AndroidManifest.xml" "$tmp/$module/manifest/"
    mv "$tmp/$module/classes.dex" "$tmp/$module/dex/"
    (cd "$tmp/$module" && zip -q -r -X "../stage/$module.zip" .)
done
bundletool build-bundle --modules="$tmp/stage/base.zip,$tmp/stage/extra.zip" \
    --output="$out/sample.aab"
bundletool validate --bundle="$out/sample.aab" > "$out/bundle.txt"
# ---- what the store does: all the splits, then those of one device
keytool -genkeypair -keystore "$tmp/store.p12" -storepass android -alias k -keyalg EC \
    -groupname secp256r1 -validity 10000 -dname "CN=store of the examples" 2>/dev/null
bundletool build-apks --bundle="$out/sample.aab" --output="$out/sample.apks" \
    --ks="$tmp/store.p12" --ks-pass=pass:android --ks-key-alias=k
echo '{"supportedAbis": ["x86_64"], "supportedLocales": ["fr"],
    "screenDensity": 320, "sdkVersion": 37}' > "$tmp/device.json"
bundletool extract-apks --apks="$out/sample.apks" --device-spec="$tmp/device.json" \
    --modules=base,extra --output-dir="$out/splits"
# [/snippet]
