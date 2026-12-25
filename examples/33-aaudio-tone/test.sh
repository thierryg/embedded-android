#!/bin/bash
# test.sh - open two kinds of streams and check that the low latency one really is faster.
cd "$(dirname "$0")" && . ../lib.sh
need_device
trap 'sh_user "rm -f $T/tone"' EXIT
push bin/tone
# latency TEXT: the mean latency, in whole milliseconds, of an output of tone
latency() { sed -n 's/^latency *\([0-9]*\)\..*/\1/p' <<<"$1"; }

# On a busy host the position of the virtual device is sometimes wrong by turns of its buffer
# (10 ms). The program says so ("impossible"): measure again, six times at most.
# measure OPTIONS...: the output of tone in the variable out; status 1 without a plausible value
measure() {
    for try in 1 2 3 4 5 6; do
        out=$(sh_user "$T/tone $* -t 0.5")
        grep -q ^impossible <<<"$out" || return 0
        echo "attempt $try: $(grep ^latency <<<"$out"), impossible"
    done
    return 1
}
skip() { echo "SKIP $1: the host is too busy for a plausible measure"; }

measure -m low -b 2 && plausible=1
fast=$out
echo "$fast"
expect "the low latency stream uses MMAP" "path +MMAP" "$fast"
expect "its burst is a few milliseconds" "burst .*\([0-9]\.[0-9] ms\)" "$fast"
slow=$(sh_user "$T/tone -m none -t 1")
echo "$slow"
expect "the normal stream is a track of AudioFlinger" "path +AudioTrack" "$slow"
a=$(latency "$fast") b=$(latency "$slow")
if [ -z "${plausible:-}" ]; then
    skip "MMAP is faster"
elif [ "${a:-999}" -lt "${b:-0}" ]; then
    ok "MMAP is faster ($a ms, $b ms)"
else
    ko "latency: $a and $b ms"
fi
if measure -m low -c; then
    expect "the callback works too" "^latency +[0-9]" "$out"
else
    expect "the callback works too (latency not measured)" "^latency .* [0-9]+ measures" "$out"
fi
expect "AudioFlinger has no track left" "0 Tracks" "$(sh_root dumpsys media.audio_flinger)"
finish
