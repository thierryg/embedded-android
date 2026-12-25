#!/bin/bash
# split.sh - make bin/split/{base,fr,de,old}.apk from the sources and from bin/splits.apk.
#
# The store does the same from an App Bundle: the base contains the code and the default resources,
# a split contains the resources of one configuration. All the files have the same package name, the
# same version and the same signature. old.apk is the whole application with a lower version, and
# other.apk is signed with another key: the system must refuse both.
set -euo pipefail
cd "$(dirname "$0")"
here=$PWD
. ../env.sh
tools=$AA_WORK/tools
work=$AA_WORK/build/splits-parts
jar=$tools/sdk/public/android.jar
rm -rf "$AA_WORK/build/splits-parts"
mkdir -p "$work" bin/split
cp -r res AndroidManifest.xml "$work/"
cd "$work"
unzip -q -o "$here/bin/splits.apk" classes.dex

# [snippet:split]
"$tools/bin/aapt2" compile --dir res -o res.zip
# Resources for French and German go to their own files; the rest stays in the base.
"$tools/bin/aapt2" link -I "$jar" --manifest AndroidManifest.xml -o base.apk \
    --split fr.apk:fr --split de.apk:de res.zip
zip -q base.apk classes.dex
# [/snippet]
"$tools/bin/aapt2" link -I "$jar" --manifest AndroidManifest.xml -o old.apk \
    --replace-version --version-code 1 --version-name 1.0 res.zip
zip -q old.apk classes.dex
cp base.apk other.apk

"$here/../container.sh" keytool -genkeypair -keystore other.jks -storepass android -alias other \
    -keyalg EC -validity 10000 -dname "CN=Another test key" 2>/dev/null
for name in base fr de old other; do
    LD_LIBRARY_PATH=$tools/lib64 "$tools/bin/zipalign" -P 16 -f 4 $name.apk aligned.apk
    key=$tools/test.jks
    [ $name != other ] || key=$work/other.jks
    # The manifest of a split does not say the minimum version, so apksigner needs the option.
    "$here/../container.sh" apksigner sign --ks "$key" --ks-pass pass:android \
        --min-sdk-version 35 --v4-signing-enabled false --out signed.apk aligned.apk
    cp signed.apk "$here/bin/split/$name.apk"
done
