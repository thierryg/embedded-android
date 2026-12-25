#!/system/bin/sh
# bench.sh - runs on the device: the two halves of the benchmark, each in its own process.
#
# Usage: bench.sh PASSES [JAR]    prints lines "MODE LANGUAGE WORK NANOSECONDS BYTES"
# JAR is kt-r8 (default) or kt-d8. R8 copies the small functions into their callers, in both
# languages, so that some differences exist only in kt-d8.
# Modes: aot      compiled by dex2oat with the filter "speed", without the JIT compiler
#        jit      nothing compiled at the start, and the JIT compiler
#        interp   the interpreter alone
# The passes mix the modes and the languages, so that a disturbance does not touch one only.
dir=${0%/*}
jar=${2:-kt-r8}
oat=$dir/oat/x86_64
mkdir -p "$oat"
dex2oat64 --dex-file="$dir/$jar.jar" --oat-file="$dir/speed.oat" --instruction-set=x86_64 \
    --compiler-filter=speed >/dev/null 2>&1

# half MODE OPTION: run both languages in new virtual machines
half() {
    for language in java kotlin; do
        dalvikvm64 "$2" -cp "$dir/$jar.jar" org.example.kt.Main $language 2>/dev/null | sed "s/^/$1 /"
    done
}
for pass in $(seq "${1:-3}"); do
    # ART finds the compiled code by its name: oat/ISA/NAME.odex, next to the file
    cp "$dir/speed.oat" "$oat/$jar.odex"; cp "$dir/speed.vdex" "$oat/$jar.vdex"
    half aot -Xusejit:false
    rm "$oat/$jar.odex" "$oat/$jar.vdex"
    half jit -Xusejit:true
    half interp -Xusejit:false
done
