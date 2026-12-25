#!/bin/bash
# test.sh - crash in six ways, read each tombstone, find the functions and the lines again.
cd "$(dirname "$0")" && . ../lib.sh
need_device
export LLVM_BIN=$NDKBIN
dir=/data/local/tests/unrestricted/h49         # crash_dump may read this directory, not /data/local/tmp
push bin/stripped/crash h49-crash
sh_user "mkdir -p $dir && cp $T/h49-crash $dir/crash && rm $T/h49-crash"
mkdir -p bin/tombstones

# Run "crash KIND" with the environment $2, and copy its tombstone here.
crash() {
    local pid name i
    pid=$(sh_user "cd $dir; $2 ./crash $1 2>/dev/null" | sed -n 's/^pid \([0-9]*\),.*/\1/p')
    for i in 1 2 3 4 5; do
        name=$(sh_root "grep -l \"^pid: $pid,.*name: crash \" /data/tombstones/tombstone_?? 2>/dev/null" | head -n 1)
        [ -n "$name" ] && break
        sleep 1
    done
    [ -n "$name" ] || return
    sh_root "cat $name" > "bin/tombstones/$1.txt"
    sh_root "rm $name $name.pb"
}

gwp="GWP_ASAN_PROCESS_SAMPLING=1 GWP_ASAN_SAMPLE_RATE=2 GWP_ASAN_RECOVERABLE=false"
while IFS='|' read -r kind environment cause function; do
    crash "$kind" "$environment"
    a=$(./tombstone.py "bin/tombstones/$kind.txt" bin)
    expect "$kind: $cause" "$cause" "$a"
    expect "$kind: in $function" "#[0-9]+ $function at crash.cpp:[0-9]+" "$a"
    expect "$kind: same report with bash" "^$" "$(./tombstone.sh "bin/tombstones/$kind.txt" bin | diff - <(echo "$a"))"
done <<E2
null||null pointer dereference|brightness_of
abort||Abort message: 'level out of range'|check_level
overflow|$gwp|GWP-ASan.*Buffer Overflow|fill
uaf|$gwp|GWP-ASan.*Use After Free|brightness_of
fdsan||fdsan: attempted to close file descriptor|close_twice
stack||stack|deeper
E2
sh_user "rm $dir/crash; rmdir $dir"
finish
