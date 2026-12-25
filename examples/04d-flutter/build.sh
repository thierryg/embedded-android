#!/bin/bash
# build.sh - what "flutter build apk --release" does, one visible step after the other.
#
# Usage: build.sh       results: bin/cross.apk (Flutter) and bin/baseline.apk (views, WebView)
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
tools=$AA_WORK/tools f=$AA_WORK/tools/flutter b=$AA_WORK/build/cross
jar=$tools/sdk/public/android.jar
box() { "$here/../container.sh" "$@"; }     # Java programs run in the container
rm -rf "$b"
mkdir -p "$b"/{assets/flutter_assets,classes,dex,gen,lib/x86_64} "$here/bin"
cp -r "$here"/{AndroidManifest.xml,src,lib,baseline} "$b/"
cd "$b"

# [snippet:dart]
# 1. Tell the compiler where each package is (the job of "flutter pub get").
{
    echo '{ "configVersion": 2, "packages": ['
    for p in "$f"/pkg/*; do
        printf '  { "name": "%s", "rootUri": "file://%s", "packageUri": "lib/", "languageVersion": "3.13" },\n' \
            "$(basename "$p")" "$p"
    done
    printf '  { "name": "cross", "rootUri": "file://%s", "packageUri": "lib/", "languageVersion": "3.13" }\n] }\n' "$b"
} > package_config.json

# 2. Dart to kernel, a binary form of the program. --tfa removes the code that is never called.
"$f/bin/dartaotruntime" "$f/bin/frontend_server.snapshot" --sdk-root "$f/sdk/" --target=flutter \
    --no-print-incremental-dependencies -Ddart.vm.profile=false -Ddart.vm.product=true \
    --delete-tostring-package-uri=dart:ui --delete-tostring-package-uri=package:flutter \
    --aot --tfa --target-os android --packages package_config.json --output-dill app.dill \
    --verbosity=error package:cross/main.dart

# 3. Kernel to machine code: an ELF library that contains the snapshot of the Dart heap and code.
"$f/bin/gen_snapshot" --deterministic --snapshot_kind=app-aot-elf --elf=lib/x86_64/libapp.so --strip app.dill
cp "$f/engine/libflutter.so" lib/x86_64/
# [/snippet]

# 4. The manifests of the assets, empty here: no image, no font.
printf '[]' > assets/flutter_assets/FontManifest.json
printf '\x0d\x00' > assets/flutter_assets/AssetManifest.bin

# 5. Java: our activity, the embedding of the engine, and what the embedding calls.
cp=$(printf '%s:' "$f"/androidx/*.jar "$f/engine/flutter.jar")$tools/kotlinc/lib/kotlin-stdlib.jar
box sh -c "javac -nowarn -Xlint:-options -source 17 -target 17 -cp '$jar:$cp' -d classes src/org/example/cross/*.java"
# R8 keeps what is reached from the manifest and from native code (rules of flutter_proguard_rules.pro).
cat > keep.pro <<'P'
-keep class org.example.cross.MainActivity { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.util.** { *; }
-dontwarn **
P
box java -cp "$tools/r8.jar" com.android.tools.r8.R8 --release --min-api 35 --lib "$jar" --pg-conf keep.pro \
    --output dex classes/org/example/cross/*.class $(tr : ' ' <<<"$cp") 2>&1 | grep -v -E '^(Info|Warning)' || true

# package DIRECTORY NAME: link the manifest, add DEX and libraries, align, sign
package() {
    (cd "$1" && LD_LIBRARY_PATH=$tools/lib64 "$tools/bin/aapt2" link -I "$jar" --manifest AndroidManifest.xml \
        -A assets --java gen -o app.apk
    (cd dex && zip -q ../app.apk ./*.dex)
    [ ! -d lib/x86_64 ] || zip -q -0 app.apk lib/x86_64/*.so
    LD_LIBRARY_PATH=$tools/lib64 "$tools/bin/zipalign" -P 16 -f 4 app.apk aligned.apk
    [ -f "$tools/test.jks" ] || box keytool -genkeypair -keystore "$tools/test.jks" -storepass android \
        -alias test -keyalg EC -validity 10000 -dname "CN=Test key of the examples" 2>/dev/null
    box apksigner sign --ks "$tools/test.jks" --ks-pass pass:android --v4-signing-enabled false \
        --out signed.apk aligned.apk
    cp signed.apk "$here/bin/$2.apk")
}
package . cross

# 6. The two reference screens.
cd baseline
mkdir -p classes dex gen
box sh -c "javac -nowarn -Xlint:-options -source 17 -target 17 -cp $jar -d classes src/org/example/baseline/*.java &&
    java -cp $tools/r8.jar com.android.tools.r8.D8 --release --min-api 35 --lib $jar --output dex \$(find classes -name '*.class')"
package . baseline
