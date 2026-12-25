#!/bin/bash
# build.sh - build the library in every form, and the application once per way to use it.
#
# Usage: build.sh          everything, into bin/
#
# There is no Gradle: every format is made with the tool that Gradle and Soong would call. The
# steps run in the container of the examples, in $AA_WORK/build/04b-shared-library.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
if [ "${1:-}" = --inside ]; then AA_WORK=$2; else . "$here/../env.sh"; fi
tools=$AA_WORK/tools
work=$AA_WORK/build/04b-shared-library
jar=$tools/sdk/public/android.jar
ndk=$tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin
abi=x86_64

# ---- outside of the container: copy the sources, run this script inside, copy the results
if [ "${1:-}" != --inside ]; then
    mkdir -p "$work" "$here/bin"
    rm -rf "$work/src" "$work/out"
    mkdir "$work/src" "$work/out"
    cp -r "$here"/{build.sh,library,ui,apk,aidl,service,app,system} "$work/src/"
    (cd "$work/src" && "$here/../container.sh" bash build.sh --inside "$AA_WORK")
    cp "$work"/out/*.* "$here/bin/"
    exit
fi

# ---- the tools
out=$work/out
aapt2() { LD_LIBRARY_PATH=$tools/lib64 "$tools/bin/aapt2" "$@"; }
d8() { java -cp "$tools/r8.jar" com.android.tools.r8.D8 --release --min-api 35 --lib "$jar" "$@"; }
r8() { java -cp "$tools/r8.jar" com.android.tools.r8.R8 --release --min-api 35 --lib "$jar" "$@"; }
compile() { javac -nowarn -source 17 -target 17 -Xlint:-options "$@"; }
native() { "$ndk/clang" --target=$abi-linux-android35 -O2 -Wall -Wextra -shared -fPIC -Wl,-z,max-page-size=16384 -o "$@"; }
step() { echo "== $*"; }
# sign IN OUT: align the archive, then sign it with the test key of the examples
sign() {
    LD_LIBRARY_PATH=$tools/lib64 "$tools/bin/zipalign" -P 16 -f 4 "$1" "$1.aligned"
    apksigner sign --ks "$tools/test.jks" --ks-pass pass:android --v4-signing-enabled false --out "$2" "$1.aligned"
}
# fill TEMPLATE WORD VALUE...: replace @WORD@ by VALUE
fill() {
    local text; text=$(cat "$1"); shift
    while [ $# -gt 0 ]; do text=${text//"@$1@"/$2}; shift 2; done
    echo "$text"
}
[ -f "$tools/test.jks" ] || keytool -genkeypair -keystore "$tools/test.jks" -storepass android \
    -alias test -keyalg EC -validity 10000 -dname "CN=Test key of the examples" 2>/dev/null
digest=$(keytool -exportcert -keystore "$tools/test.jks" -storepass android -alias test 2>/dev/null |
    sha256sum | cut -d' ' -f1)
tmp=$work/tmp
rm -rf "$tmp"; mkdir "$tmp"

# [snippet:jar]
# ---- 1. the JAR: class files in a ZIP archive, for the compiler
# greeting VERSION: out/greeting-VERSION.jar
greeting() {
    mkdir -p "$tmp/jar$1"
    sed "s/int VERSION = 1/int VERSION = $1/" library/Greeting.java > "$tmp/jar$1/Greeting.java"
    compile -cp "$jar" -d "$tmp/jar$1/classes" "$tmp/jar$1/Greeting.java"
    jar --create --file "$out/greeting-$1.jar" -C "$tmp/jar$1/classes" .
}
# ---- 2. the same JAR with DEX inside: the form that a device can load
dexed() {
    d8 --output "$out/greeting-$1-dex.jar" "$out/greeting-$1.jar"
}
# [/snippet]

# [snippet:aar]
# ---- 3. the AAR: classes.jar, resources that are not linked, native code, rules for R8
aar() {
    local d=$tmp/aar
    mkdir -p "$d/jni/$abi" "$tmp/uigen"
    aapt2 compile --dir ui/res -o "$tmp/ui-res.zip"
    # A link without a result: only to give R.java to the compiler, and the list R.txt
    aapt2 link --static-lib -I "$jar" --manifest ui/AndroidManifest.xml --java "$tmp/uigen" \
        --output-text-symbols "$d/R.txt" -o "$tmp/ui-static.apk" "$tmp/ui-res.zip"
    compile -cp "$jar:$out/greeting-1.jar" -d "$tmp/ui-classes" ui/GreetingUi.java \
        "$tmp/uigen/org/example/greeting/ui/R.java"
    rm "$tmp"/ui-classes/org/example/greeting/ui/R*.class   # the application generates its own
    jar --create --file "$d/classes.jar" -C "$tmp/ui-classes" .
    native "$d/jni/$abi/libgreeting.so" ui/jni/greeting.c
    cp -r ui/AndroidManifest.xml ui/proguard.txt ui/res "$d/"
    (cd "$d" && zip -q -r -X "$out/greeting-ui-1.aar" \
        AndroidManifest.xml classes.jar R.txt proguard.txt res jni)
}
# [/snippet]

# [snippet:apk]
# ---- 4. the library as a package: DEX and linked resources, with a version and a signature
library_apk() {
    local d=$tmp/apk$1
    mkdir -p "$d/dex" "$d/gen"
    fill apk/AndroidManifest.xml VERSION "$1" > "$d/AndroidManifest.xml"
    # --shared-lib: the package number of the identifiers is 0, the device will choose it
    aapt2 link --shared-lib -I "$jar" --manifest "$d/AndroidManifest.xml" --java "$d/gen" \
        -o "$d/lib.apk" "$tmp/ui-res.zip"
    compile -cp "$jar:$out/greeting-$1.jar" -d "$d/classes" ui/GreetingUi.java \
        "$d/gen/org/example/greeting/ui/R.java"
    d8 --output "$d/dex" "$out/greeting-$1.jar" $(find "$d/classes" -name '*.class')
    (cd "$d/dex" && zip -q ../lib.apk classes.dex)
    mkdir "$d/lib"
    cp -r "$tmp/aar/jni/$abi" "$d/lib/"
    (cd "$d" && zip -q -0 -r lib.apk lib)
    sign "$d/lib.apk" "$out/greeting-library-$1.apk"
}
# [/snippet]

# ---- 5. the service
service_apk() {
    local d=$tmp/service$1
    mkdir -p "$d/dex"
    fill service/AndroidManifest.xml VERSION "$1" > "$d/AndroidManifest.xml"
    aapt2 link -I "$jar" --manifest "$d/AndroidManifest.xml" -o "$d/service.apk"
    compile -cp "$jar:$out/greeting-$1.jar" -d "$d/classes" service/GreetingService.java "$tmp/aidl/org/example/greeting/IGreeting.java"
    d8 --output "$d/dex" "$out/greeting-$1.jar" $(find "$d/classes" -name '*.class')
    (cd "$d/dex" && zip -q ../service.apk classes.dex)
    sign "$d/service.apk" "$out/greeting-service-$1.apk"
}

# ---- 6. the application
# app WAY LINE_OF_THE_MANIFEST [JAR...]: the JAR files are copied into the DEX of the application
app() {
    local way=$1 line=$2 d=$tmp/app-$1; shift 2
    mkdir -p "$d/dex"
    fill app/AndroidManifest.xml WAY "$way" LIBRARIES "$line" > "$d/AndroidManifest.xml"
    aapt2 link -I "$jar" --manifest "$d/AndroidManifest.xml" -o "$d/app.apk"
    d8 --output "$d/dex" "$@" $(find "$tmp/app-classes" -name '*.class')
    (cd "$d/dex" && zip -q ../app.apk classes.dex)
    if [ "$way" = dynamic ]; then
        mkdir "$d/assets"
        cp "$out/greeting-1-dex.jar" "$d/assets/greeting.jar"
        cp "$out/libgreeting.example.so" "$d/assets/libpublic.so"
        (cd "$d" && zip -q -r app.apk assets)
    fi
    if [ "$way" = static ]; then                            # see app/client.c
        mkdir -p "$d/lib/$abi"
        native "$d/lib/$abi/libclient.so" app/client.c
        (cd "$d" && zip -q -0 -r app.apk lib)
    fi
    sign "$d/app.apk" "$out/app-$way.apk"
}

# [snippet:use-aar]
# app_aar: what a build system does with an AAR: link its resources again, together with those of
# the application, generate its class R, copy its native code, and give all the classes to R8
app_aar() {
    local d=$tmp/app-aar lib=$tmp/app-aar/aar
    mkdir -p "$d/dex" "$d/gen" "$lib"
    unzip -q "$out/greeting-ui-1.aar" -d "$lib"
    fill app/AndroidManifest.xml WAY aar LIBRARIES "" > "$d/AndroidManifest.xml"
    aapt2 compile --dir "$lib/res" -o "$d/lib-res.zip"
    aapt2 link -I "$jar" --manifest "$d/AndroidManifest.xml" --java "$d/gen" \
        --extra-packages org.example.greeting.ui --auto-add-overlay --proguard "$d/aapt.pro" \
        -o "$d/app.apk" "$d/lib-res.zip"
    compile -cp "$jar" -d "$d/classes" $(find "$d/gen" -name '*.java')
    r8 --output "$d/dex" --pg-conf "$d/aapt.pro" --pg-conf "$lib/proguard.txt" \
        --pg-map-output "$out/mapping.txt" "$lib/classes.jar" "$out/greeting-1.jar" \
        $(find "$d/classes" "$tmp/app-classes" -name '*.class')
    (cd "$d/dex" && zip -q ../app.apk classes.dex)
    mkdir "$d/lib"
    cp -r "$lib/jni/$abi" "$d/lib/"
    (cd "$d" && zip -q -0 -r app.apk lib)                   # stored: mapped from the package
    sign "$d/app.apk" "$out/app-aar.apk"
}
# [/snippet]

step "the library: JAR, JAR with DEX, AAR, package"
for version in 1 2; do greeting $version; dexed $version; done
aar
for version in 1 2; do library_apk $version; done
step "the service"
mkdir "$tmp/aidl"
LD_LIBRARY_PATH=$tools/lib64 "$tools/bin/aidl" --lang=java --min_sdk_version=35 -I aidl \
    -o "$tmp/aidl" aidl/org/example/greeting/IGreeting.aidl
sed -i '/@android.annotation.Hide$/d' "$tmp/aidl/org/example/greeting/IGreeting.java"    # not in the public SDK
for version in 1 2; do service_apk $version; done
step "the native library of the system"
native "$out/libgreeting.example.so" system/public.c

step "the application, compiled once against version 1"
compile -cp "$jar:$out/greeting-1.jar:$tmp/aar/classes.jar" -d "$tmp/app-classes" app/*.java \
    "$tmp/aidl/org/example/greeting/IGreeting.java"
library='<uses-library android:name="org.example.greeting"'
static='<uses-static-library android:name="org.example.greeting" android:version="1"'
app jar "" "$out/greeting-1.jar"
app_aar
app uses "$library /><uses-native-library android:name=\"libgreeting.example.so\" android:required=\"false\" />"
app optional "$library android:required=\"false\" />"
app fallback "$library android:required=\"false\" />" "$out/greeting-1.jar"
app static "$static android:certDigest=\"$digest\" />"
app service ""
app dynamic ""
