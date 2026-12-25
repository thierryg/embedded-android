#!/bin/bash
# fetch.sh - fetch the parts of Flutter that a release build for Android needs (90 MB on disk;
# the SDK takes more than 1 GB) into $AA_WORK/tools/flutter. Everything comes from the servers of the
# project, for one version of the framework and the engine that this version asks for.
#
#   engine/   libflutter.so (stripped) and flutter.jar, the part of the engine written in Java
#   bin/      dartaotruntime, frontend_server (Dart to kernel), gen_snapshot (kernel to ELF)
#   sdk/      the core libraries of Dart, compiled for Flutter (dart:ui included)
#   pkg/      sources of the framework and of the packages that it uses
#   androidx/ the libraries that flutter.jar calls
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
FRAMEWORK=fd84ba6db81a704a5cc59ea539c3ecc244c930b3     # Flutter 3.50.4, stable, December 2026
ENGINE=9cd60c2018612c4602571f959abc20236181c996        # bin/internal/engine.version of 3.50.4
infra=https://storage.googleapis.com/flutter_infra_release/flutter/$ENGINE
maven=https://storage.googleapis.com/download.flutter.io/io/flutter
t=$AA_WORK/tools/flutter
[ -f "$t/complete" ] && exit
mkdir -p "$t"/{engine,bin,sdk,pkg,androidx}

get() { [ -s "$2" ] || { curl -fsSL --retry 2 -o "$2.part" "$1" && mv "$2.part" "$2"; }; }
member() { [ -s "$3" ] || { "$here/zipget.sh" "$1" "$2" "$3.part" && mv "$3.part" "$3"; }; }

member $infra/dart-sdk-linux-x64.zip dart-sdk/bin/dartaotruntime "$t/bin/dartaotruntime"
member $infra/linux-x64/artifacts.zip frontend_server_aot.dart.snapshot "$t/bin/frontend_server.snapshot"
member $infra/android-x64-release/linux-x64.zip gen_snapshot "$t/bin/gen_snapshot"
for f in platform_strong.dill vm_outline_strong.dill; do
    member $infra/flutter_patched_sdk_product.zip flutter_patched_sdk_product/$f "$t/sdk/$f"
done
chmod +x "$t"/bin/{dartaotruntime,gen_snapshot}
if [ ! -s "$t/engine/libflutter.so" ]; then
    get $maven/x86_64_release/1.0.0-$ENGINE/x86_64_release-1.0.0-$ENGINE.jar "$t/engine/x64.jar"
    unzip -p "$t/engine/x64.jar" lib/x86_64/libflutter.so > "$t/engine/full.so"
    "$AA_WORK"/tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-strip -o "$t/engine/libflutter.so" "$t/engine/full.so"
    rm "$t/engine/full.so" "$t/engine/x64.jar"
fi
get $maven/flutter_embedding_release/1.0.0-$ENGINE/flutter_embedding_release-1.0.0-$ENGINE.jar "$t/engine/flutter.jar"

if [ ! -d "$t/pkg/flutter" ]; then
    get "https://flutter.googlesource.com/mirrors/flutter/+archive/$FRAMEWORK/packages/flutter/lib.tar.gz" "$t/pkg/flutter.tgz"
    mkdir -p "$t/pkg/flutter/lib"
    tar -xzf "$t/pkg/flutter.tgz" -C "$t/pkg/flutter/lib"
    rm "$t/pkg/flutter.tgz"
fi
for p in characters-1.4.1 collection-1.19.1 listen-1.0.1 material_color_utilities-0.13.0 meta-1.19.0 vector_math-2.4.3; do
    [ -d "$t/pkg/${p%-*}" ] && continue
    mkdir -p "$t/pkg/${p%-*}"
    curl -fsSL "https://pub.dev/api/archives/$p.tar.gz" | tar -xz -C "$t/pkg/${p%-*}"
done

# aar URL NAME: keep the classes only; these libraries have no resources that we need
aar() { [ -s "$t/androidx/$2.jar" ] || { get "$1" "$t/androidx/$2.aar"; unzip -p "$t/androidx/$2.aar" classes.jar > "$t/androidx/$2.jar"; rm "$t/androidx/$2.aar"; }; }
google=https://dl.google.com/dl/android/maven2/androidx
for a in lifecycle/lifecycle-runtime/2.7.0 tracing/tracing/1.2.0 core/core/1.13.1 window/window/1.2.0 \
    window/window-java/1.2.0 window/extensions/core/core/1.0.0; do
    n=$(basename "$(dirname "$a")")
    aar "$google/$a/$n-$(basename "$a").aar" "$(dirname "$a" | tr / -)"
done
aar https://repo1.maven.org/maven2/com/getkeepsafe/relinker/relinker/1.4.5/relinker-1.4.5.aar relinker
for a in lifecycle/lifecycle-common/2.7.0 annotation/annotation-jvm/1.8.1 arch/core/core-common/2.2.0 collection/collection-jvm/1.4.2; do
    n=$(basename "$(dirname "$a")")
    get "$google/$a/$n-$(basename "$a").jar" "$t/androidx/$n.jar"
done
get https://repo1.maven.org/maven2/org/jetbrains/kotlinx/kotlinx-coroutines-core-jvm/1.9.0/kotlinx-coroutines-core-jvm-1.9.0.jar \
    "$t/androidx/coroutines.jar"
aar "$google/arch/core/core-runtime/2.2.0/core-runtime-2.2.0.aar" core-runtime
(cd "$t" && sha256sum --check --quiet "$here/SHA256SUMS") || { echo "fetch.sh: bad checksum in $t" >&2; exit 1; }
touch "$t/complete"
