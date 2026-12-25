#!/bin/bash
# framestats.sh - where does the time of a frame go?
#
# Usage: dumpsys gfxinfo PACKAGE framestats | framestats.sh [--frames]
#
# Same output as framestats.py: the duration of each phase of the last frames, in milliseconds.
set -euo pipefail
LC_ALL=C awk -v show="${1:-}" -F, '
function phase(name, from, to) { np++; label[np] = name; first[np] = from; last[np] = to }
# rank(PERCENT): the value of the sorted array v[1..n] below which PERCENT % of them are.
function rank(percent,  i) { i = int((n * percent + 99) / 100); return v[i < 1 ? 1 : i] / 1e6 }
BEGIN {
    phase("wait for the UI thread", "IntendedVsync", "HandleInputStart")
    phase("input", "HandleInputStart", "AnimationStart")
    phase("animation", "AnimationStart", "PerformTraversalsStart")
    phase("measure and layout", "PerformTraversalsStart", "DrawStart")
    phase("record (draw)", "DrawStart", "SyncQueued")
    phase("wait for RenderThread", "SyncQueued", "SyncStart")
    phase("sync", "SyncStart", "IssueDrawCommandsStart")
    phase("issue commands", "IssueDrawCommandsStart", "SwapBuffers")
    phase("GPU, swap", "SwapBuffers", "FrameCompleted")
    phase("TOTAL", "IntendedVsync", "FrameCompleted")
}
{ sub(/[ \r]+$/, "") }
/^ *---PROFILEDATA---$/ { inside = !inside; header = 0; next }
!inside || !NF { next }
!header { for (i = 1; i <= NF; i++) col[$i] = i; header = 1; next }
# A flag marks the first frame of a window, or one that was not displayed. The time of an event
# that has not happened yet is the largest integer.
$col["Flags"] == 0 && $col["FrameCompleted"] < 2^62 {
    n++
    for (p = 1; p <= np; p++) d[p, n] = $col[last[p]] - $col[first[p]]
    islate = ($col["FrameCompleted"] - $col["FrameDeadline"] > 0)
    late += islate
    if (show == "--frames")
        printf "frame %9s %8.1f ms %s\n", $col["FrameTimelineVsyncId"], d[np, n] / 1e6,
            islate ? "late" : "ok"
}
END {
    if (!n) { print "framestats: no frame" > "/dev/stderr"; exit 1 }
    printf "%-24s%9s%9s%9s\n", "phase", "median", "90 %", "max"
    for (p = 1; p <= np; p++) {
        for (i = 1; i <= n; i++) {              # insertion sort: at most 120 frames
            x = d[p, i]
            for (j = i - 1; j >= 1 && v[j] > x; j--) v[j + 1] = v[j]
            v[j + 1] = x
        }
        printf "%-24s%9.1f%9.1f%9.1f\n", label[p], rank(50), rank(90), v[n] / 1e6
    }
    printf "%d frames, %d after their deadline\n", n, late
}'
