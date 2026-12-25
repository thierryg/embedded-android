#!/bin/bash
# build.sh - build polyglot.apk, one function for each language. No Gradle, no hidden step.
#
# Usage: build.sh [x86_64|aarch64]     the result is bin/polyglot.apk; intermediate files are in
#                                      $AA_WORK/build/polyglot. A language whose compiler is
#                                      missing is skipped, and the application shows "not built".
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../env.sh"
ABI=${1:-x86_64}
case $ABI in x86_64) dir=x86_64 goarch=amd64 nimcpu=amd64 ;; aarch64) dir=arm64-v8a goarch=arm64 nimcpu=arm64 ;; esac
tools=$AA_WORK/tools lang=$AA_WORK/tools/lang
ndk=$tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin
jar=$tools/sdk/public/android.jar
target=$ABI-linux-android35
pages=-Wl,-z,max-page-size=16384            # required on devices with pages of 16 KB
b=$AA_WORK/build/polyglot
lib=$b/lib/$dir
built=() skipped=()

rm -rf "$b"
mkdir -p "$lib" "$b"/{assets,dex,classes,gen,t} "$here/bin"
cp -r "$here"/{AndroidManifest.xml,src,lang,glue} "$b"
cd "$b"

cc() { "$ndk/clang" --target=$target -O2 -Wall "$@"; }
so() { cc -shared -fPIC $pages -Wl,-s -o "$lib/liblongest_$1.so" "${@:2}"; }
box() { "$here/../container.sh" "$@"; }     # Java programs run in the container
d8() { box java -cp "$tools/r8.jar" com.android.tools.r8.D8 --release --min-api 35 --lib "$jar" "$@"; }

# ---- Compiled to DEX. Each language gets its own classesN.dex, which makes its size visible. ----
java_app() {     # classes.dex: the activity; classes2.dex: the function in Java
    cp lang/JavaLongest.java lang/KotlinLongest.kt src/org/example/polyglot/
    [ -d "$lang/clojure" ] || return 1
    box "$tools/kotlinc/bin/kotlinc" -nowarn -jvm-target 17 -cp "$jar" -d classes src/org/example/polyglot/KotlinLongest.kt
    box sh -c "javac -nowarn -Xlint:-options -source 17 -target 17 -d classes \
        -cp $jar:classes:$lang/clojure/clojure.jar src/org/example/polyglot/*.java"
    mkdir -p java
    mv classes/org/example/polyglot/JavaLongest.class java/
    d8 --classpath classes --classpath java --classpath "$lang/clojure/clojure.jar" --output t \
        $(find classes -name '*.class' ! -name 'Kotlin*' ! -path '*META-INF*')
    mv t/classes.dex dex/classes.dex
    d8 --output t java/JavaLongest.class
    mv t/classes.dex dex/classes2.dex
}
# [snippet:kotlin]
kotlin() {       # classes3.dex: R8 follows the calls and drops the rest of the standard library
    printf '%s\n' '-keep class org.example.polyglot.KotlinLongest { *; }' \
        '-dontwarn org.jetbrains.annotations.**' > keep.pro
    box java -cp "$tools/r8.jar" com.android.tools.r8.R8 --release --min-api 35 --lib "$jar" \
        --pg-conf keep.pro --output t classes/org/example/polyglot/Kotlin*.class "$tools/kotlinc/lib/kotlin-stdlib.jar"
    mv t/classes.dex dex/classes3.dex
}
# [/snippet]
clojure() {      # classes4.dex: our namespace, compiled ahead of time, and all of Clojure
    [ -d "$lang/spec" ] && [ -d "$lang/core-specs" ] || return 1
    mkdir -p clj
    box java -Dclojure.compile.path=clj -cp "$lang/clojure/clojure.jar:$lang/spec/spec.jar:$lang/core-specs/core-specs.jar:lang:clj" \
        clojure.lang.Compile longest
    d8 --output t $(find clj -name 'longest*.class') "$lang"/{clojure/clojure,spec/spec,core-specs/core-specs}.jar
    mv t/classes.dex dex/classes4.dex
    mkdir -p clojure && unzip -qo "$lang/clojure/clojure.jar" clojure/version.properties
}

# ---- Compiled to a native library. ----
c()   { so c lang/longest.c; }
cpp() { "$ndk/clang++" --target=$target -std=c++20 -O2 -Wall -shared -fPIC $pages -Wl,-s -static-libstdc++ \
            -o "$lib/liblongest_cpp.so" lang/longest.cpp; }
# [snippet:rust]
rust() {         # std for Android if rustup installed it; otherwise only "core", which needs no
                 # system: the library of the host is good if the processor is the same
    command -v rustc >/dev/null || return 1
    local t=$ABI-linux-android
    [ -d "$(rustc --print sysroot)/lib/rustlib/$t" ] || t=$(rustc -vV | sed -n 's/host: //p')
    [ "${t%%-*}" = "$ABI" ] || return 1
    rustc --edition 2021 --crate-type staticlib --target "$t" -O -C panic=abort \
        -C relocation-model=pic -o t/librust.a lang/longest.rs
    so rust -Wl,-u,Java_org_example_polyglot_Natives_rust -Wl,--gc-sections t/librust.a
}
# [/snippet]
# [snippet:go]
go() {           # the linker of Go calls clang, which knows where the libraries of Android are
    local go=$tools/go/bin/go
    [ -x "$go" ] || go=$(type -P go) || return 1
    GOOS=android GOARCH=$goarch CGO_ENABLED=1 CC="$ndk/clang --target=$target" \
    GOCACHE=$b/gocache GOPATH=$b/gopath GOTOOLCHAIN=local GO111MODULE=off GOFLAGS=-buildvcs=false GOMAXPROCS=4 \
        "$go" build -p 4 -buildmode=c-shared -trimpath -ldflags "-s -w -extldflags $pages" \
        -o "$lib/liblongest_golang.so" lang/longest.go
}
# [/snippet]
# [snippet:pascal]
pascal() {       # 1. compile the run time (unit System) for Android; 2. our library; 3. link
    local rtl=$lang/fpc-rtl/rtl o=$b/pascal
    [ $ABI = x86_64 ] && command -v ppcx64 >/dev/null && [ -d "$rtl" ] || return 1
    mkdir -p "$o"
    local fpc=(ppcx64 -Tandroid -n -v0 -Cg "-FU$o")
    (cd "$rtl/android" && "${fpc[@]}" -O2 -Fi../inc -Fi../x86_64 -Fi../unix -Fix86_64 -Fi../linux \
        -Fi../linux/x86_64 -dx86_64 -Us -Sg ../linux/system.pp && "${fpc[@]}" "-Fu$o" ../inc/fpintres.pp) >/dev/null
    cc -c -x assembler -Wa,--defsym,CPU64=1 -o "$o/dllprt0.o" "$rtl/android/dllprt0.as"
    "${fpc[@]}" -O3 -s "-Fu$o" lang/longest.pas >/dev/null      # -s: do not link
    # Free Pascal 3.2 would ask the linker for pages of 4 KB: we call it ourselves.
    echo '{ global: Java_*; local: *; };' > "$o/exports"
    so pascal "$o"/{dllprt0,longest,system}.o -Wl,--gc-sections -Wl,--version-script="$o/exports" \
        -Wl,--defsym=FPC_JNI_ON_LOAD=0 -Wl,--defsym=FPC_LIB_MAIN_ANDROID=PASCALMAIN -llog
}
# [/snippet]
nim() {          # Nim writes C files and calls the compiler that we give
    [ -x "$lang/nim/bin/nim" ] || return 1
    "$lang/nim/bin/nim" c --hints:off --app:lib -d:release --mm:arc --os:android --cpu:$nimcpu -d:androidNDK \
        --cc:clang --clang.exe:"$ndk/clang" --clang.linkerexe:"$ndk/clang" --passC:--target=$target \
        --passL:"--target=$target $pages -Wl,-s" --nimcache:"$b/nimcache" -o:"$lib/liblongest_nim.so" lang/longest.nim
}

# ---- An interpreter in a native library, and the program in assets/. ----
lua() {
    [ -d "$lang/lua" ] || return 1
    cp lang/longest.lua assets/
    so lua -DLUA_USE_LINUX -I"$lang/lua/src" glue/lua.c $(ls "$lang"/lua/src/*.c | grep -v -E '/(lua|luac|onelua)\.c$') -lm -ldl
}
quickjs() {
    [ -d "$lang/quickjs" ] || return 1
    so quickjs -w -I"$lang/quickjs" glue/quickjs.c "$lang/quickjs/quickjs-amalgam.c" -lm
}
# [snippet:python]
python() {       # libpython3.15.so comes from python.org; only the modules that we use are added
    local p=$lang/python-$ABI/prefix
    [ -d "$p" ] || return 1
    so python -I"$p/include/python3.15" glue/python.c -L"$p/lib" -lpython3.15 -llog
    "$ndk/llvm-strip" -o "$lib/libpython3.15.so" "$p/lib/libpython3.15.so"
    cp lang/longest.py t/
    (cd t && zip -q -0 "$b/assets/python3.zip" longest.py)
    # the smallest set with which the interpreter starts; most modules of the core are frozen in
    # libpython; _android_support sends stdout and stderr to the log of Android
    (cd "$p/lib/python3.15" && zip -q -0 "$b/assets/python3.zip" encodings/{__init__,aliases,utf_8,latin_1,ascii}.py \
        _android_support.py threading.py types.py _weakrefset.py)
}
# [/snippet]

java_app || { echo "build.sh: run ./fetch.sh first" >&2; exit 1; }
for f in ${ONLY:-kotlin clojure c cpp rust go pascal nim lua quickjs python}; do
    set +e
    (set -e; $f)          # a subshell: the first command that fails ends this language only
    if [ $? = 0 ]; then built+=($f); else skipped+=($f); fi
    set -e
done
cp lang/longest.js assets/

# ---- Package, align, sign. The libraries are stored: Android maps them from the package. ----
export LD_LIBRARY_PATH=$tools/lib64
"$tools/bin/aapt2" link -I "$jar" --manifest AndroidManifest.xml -A assets --java gen -o app.apk
(cd dex && zip -q ../app.apk ./*.dex)
[ -d clojure ] && zip -q app.apk clojure/version.properties
zip -q -0 app.apk "lib/$dir"/*.so
"$tools/bin/zipalign" -P 16 -f 4 app.apk aligned.apk
unset LD_LIBRARY_PATH
[ -f "$tools/test.jks" ] || box keytool -genkeypair -keystore "$tools/test.jks" -storepass android \
    -alias test -keyalg EC -validity 10000 -dname "CN=Test key of the examples" 2>/dev/null
box apksigner sign --ks "$tools/test.jks" --ks-pass pass:android --v4-signing-enabled false --out signed.apk aligned.apk
cp signed.apk "$here/bin/polyglot.apk"
rm -rf gocache gopath nimcache pascal
echo "built:   java ${built[*]}"
echo "skipped: ${skipped[*]:-none}"
