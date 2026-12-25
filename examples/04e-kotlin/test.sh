#!/bin/bash
# test.sh - check what the compiler generates, the size of the DEX files, and three demonstrations.
cd "$(dirname "$0")" && . ../lib.sh
cat bin/build.txt
# size FILE: the size of the DEX file, from the report of build.sh
size() { sed -n "s/^$1 classes.dex: \([0-9]*\) bytes.*/\1/p" bin/build.txt; }
expect "R8 removes the unused part of the library" "yes" \
    "$([ $(($(size kotlin-r8.jar) * 100)) -lt "$(size kotlin-d8.jar)" ] && echo yes)"

members=$(./show.sh)
expect "default arguments: a second method with a mask" 'connect\$default\(.*String, int, boolean, int' "$members"
expect "value class: an int in the signature" 'int pause-[A-Za-z0-9_-]+\(int\)' "$members"
expect "data class: copy and components" 'int component2\(\)' "$members"
expect "a parameter is checked" "checkNotNullParameter" "$(./show.sh ConstructsKt shout)"
expect "the state machine has a switch on the label" "tableswitch .*0 to 2" "$(./show.sh SuspendKt measure)"

need_device
sh_user "mkdir -p $T/kt04e"
for file in bin/kt-d8.jar bin/kt-r8.jar bench.sh; do push $file; sh_user "mv $T/${file#bin/} $T/kt04e/"; done
# demo JAR NAME: one demonstration of the program
demo() { sh_user "CLASSPATH=$T/kt04e/$1 app_process /system/bin org.example.kt.Main $2 2>&1"; }

out=$(demo kt-r8.jar suspend); echo "$out"
expect "two coroutines share one thread" "A starts .*B starts .*A continues .*B continues" "$(tr '\n' ' ' <<<"$out")"
out=$(demo kt-r8.jar structured); echo "$out"
expect "a failure cancels the other child" "slow: cancelled.* caller: no such sensor" "$(tr '\n' ' ' <<<"$out")"
expect "a timeout cancels a loop" "result of the timeout: null" "$out"
out=$(demo kt-d8.jar interop); echo "$out"
expect "Java uses the Kotlin class" "443 localhost example.org 5 1 false" "$out"
expect "a null from Java is refused at the border" "Parameter specified as non-null is null" "$out"

# One pass of the benchmark: only the allocations are stable enough for a test.
out=$(sh_user "sh $T/kt04e/bench.sh ${PASSES:-1}")
sort <<<"$out" | awk '{ k = $1 " " $2 " " $3; if (!(k in ns) || $4 < ns[k]) ns[k] = $4; bytes[k] = $5 }
    END { for (k in ns) printf "%-34s %9.1f us %7d bytes\n", k, ns[k] / 1000, bytes[k] }' | sort
bytes() { awk -v w="$1" '$1 " " $2 " " $3 == w { print $5; exit }' <<<"$out"; }
expect "a chain of lists allocates 16 KB" "^16[0-9]{3}$" "$(bytes "interp Kotlin pipeline")"
expect "an inline function allocates nothing" "^0$" "$(bytes "interp Kotlin function-inline")"
sh_user "cd $T/kt04e && rm -r oat *.jar *.oat *.vdex bench.sh && rmdir $T/kt04e"
finish
