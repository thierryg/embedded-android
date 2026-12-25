#!/system/bin/sh
# bench.sh - runs on the device, as the user "shell", in a directory of its own.
#
# Usage: bench.sh PASSES    prints lines "MODE LOOP FIRST MEDIAN RESULT", times in microseconds.
# Modes:
#   cpp      cbench, compiled by the NDK with -O2
#   aot+jit  code compiled by dex2oat with the filter "speed", and the JIT compiler
#   aot      the same without the JIT compiler
#   jit      no compiled code at the start, and the JIT compiler
#   nterp    no compiled code and no JIT compiler: the interpreter in assembly
#   switch   the interpreter in C++, that debugging uses (-Xint)
# Each pass runs the six modes one after the other, so that a disturbance of the machine does
# not touch one mode only. Keep the median of the passes.
dir=${0%/*}
apk=$dir/javabench.apk
oat=$dir/oat/x86_64

# java MODE ROUNDS OPTION: one run in a new virtual machine
java() {
    dalvikvm64 "$3" -cp "$apk" org.example.bench.Main "$2" | sed "s/^/$1 /"
}

mkdir -p "$oat"
dex2oat64 --dex-file="$apk" --oat-file="$dir/javabench.speed" --instruction-set=x86_64 \
    --compiler-filter=speed --runtime-arg -Xms64m --runtime-arg -Xmx512m >/dev/null 2>&1
# ART finds the compiled code by its name, oat/ISA/NAME.odex next to the file
compiled() { cp "$dir/javabench.speed" "$oat/javabench.odex"; cp "$dir/javabench.vdex" "$oat/"; }
bare() { rm -f "$oat/javabench.odex" "$oat/javabench.vdex"; }

for pass in $(seq "${1:-3}"); do
    "$dir/cbench" 15 | sed 's/^/cpp /'
    compiled
    java aot+jit 15 -Xusejit:true
    java aot 15 -Xusejit:false
    bare
    java jit 25 -Xusejit:true
    java nterp 5 -Xusejit:false
    java switch 3 -Xint
done
