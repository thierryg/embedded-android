#!/bin/bash
# build.sh - from Kotlin and Java to DEX, with the duration and the result of each step.
#
# Usage: build.sh TOOLS COROUTINES.JAR      in a directory that contains src/ and keep.txt
set -euo pipefail
tools=$1 coroutines=$2 android=$1/sdk/public/android.jar stdlib=$1/kotlinc/lib/kotlin-stdlib.jar
rm -rf classes && mkdir classes

# step NAME COMMAND...: run a command and print how long it took.
step() {
    local name=$1 start
    shift
    start=$(date +%s%N)
    "$@"
    printf '%-8s %5d ms\n' "$name" $((($(date +%s%N) - start) / 1000000))
}
# r8 CLASS ARGS...: one of the two programs of the file r8.jar.
r8() { java -cp "$tools/r8.jar" "com.android.tools.r8.$@"; }

# 1. kotlinc reads the Java sources too, to know their classes, but compiles only the .kt files.
step kotlinc "$tools/kotlinc/bin/kotlinc" -nowarn -jvm-target 17 -no-stdlib -d classes \
    -cp "$android:$stdlib:$coroutines" src
# 2. javac sees the result of kotlinc: each language can call the other.
step javac javac -nowarn -source 17 -target 17 -Xlint:-options -d classes \
    -cp "$android:classes:$stdlib" $(find src -name '*.java')
# 3. D8 translates everything, libraries included. R8 also removes what is not used.
classes=$(find classes -name '*.class')
step D8 r8 D8 --release --min-api 35 --lib "$android" --output kt-d8.jar $classes "$stdlib" "$coroutines"
step R8 r8 R8 --release --min-api 35 --lib "$android" --output kt-r8.jar --pg-conf keep.txt \
    $classes "$stdlib" "$coroutines" 2> >(grep -v -i warning >&2 || true)
echo "our classes: $(find classes -name '*.class' | wc -l), $(cat $classes | wc -c) bytes"
echo "libraries: kotlin-stdlib $(wc -c < "$stdlib") bytes, coroutines $(wc -c < "$coroutines") bytes"

# dex_line FILE: size and number of methods; the count of method_ids is at offset 88 of the header.
dex_line() {
    local dex
    for dex in $(unzip -Z1 "$1" | grep '\.dex$'); do
        unzip -p "$1" "$dex" > one.dex
        printf '%s %s: %d bytes, %d methods referenced\n' "$1" "$dex" "$(wc -c < one.dex)" \
            "$(od -An -j 88 -N 4 -t u4 one.dex)"
    done
}
dex_line kt-d8.jar
dex_line kt-r8.jar

# 4. The two halves of the benchmark alone: what the same program costs in each language.
half() {
    local name=$1 main=$2 tool
    shift 2
    echo "-keep class org.example.kt.$main { public static void main(java.lang.String[]); }" > half.txt
    echo "-dontwarn org.jetbrains.annotations.**" >> half.txt
    r8 D8 --release --min-api 35 --lib "$android" --output "$name-d8.jar" "$@"
    r8 R8 --release --min-api 35 --lib "$android" --output "$name-r8.jar" --pg-conf half.txt "$@"
    for tool in d8 r8; do dex_line "$name-$tool.jar"; done
}
c=classes/org/example/kt
half java BenchJava $c/Bench.class $c/BenchJava*.class
half kotlin BenchKotlinKt $c/Bench.class $c/BenchKotlin*.class $c/Couple.class "$stdlib"
