#!/usr/bin/env python3
"""framestats.py - where does the time of a frame go?

Usage: dumpsys gfxinfo PACKAGE framestats | framestats.py [--frames]

It reads the CSV of the last 120 frames of each window, and prints the duration of each phase in
milliseconds: median, 90th percentile, and maximum. --frames prints one line per frame first.
framestats.sh does the same with awk.
"""
import sys

# [snippet:phases]
PHASES = [  # name, column where it starts, column where it ends
    ("wait for the UI thread", "IntendedVsync", "HandleInputStart"),
    ("input", "HandleInputStart", "AnimationStart"),
    ("animation", "AnimationStart", "PerformTraversalsStart"),
    ("measure and layout", "PerformTraversalsStart", "DrawStart"),
    ("record (draw)", "DrawStart", "SyncQueued"),
    ("wait for RenderThread", "SyncQueued", "SyncStart"),
    ("sync", "SyncStart", "IssueDrawCommandsStart"),
    ("issue commands", "IssueDrawCommandsStart", "SwapBuffers"),
    ("GPU, swap", "SwapBuffers", "FrameCompleted"),
    ("TOTAL", "IntendedVsync", "FrameCompleted"),
]
# [/snippet]


def read_frames(lines):
    """Yields one dictionary {column: nanoseconds} for each complete frame."""
    header, inside = None, False
    for line in lines:
        line = line.strip().rstrip(",")
        if line == "---PROFILEDATA---":
            inside, header = not inside, None
        elif inside and header is None:
            header = line.split(",")
        elif inside and line:
            frame = dict(zip(header, map(int, line.split(","))))
            # A flag marks the first frame of a window, or one that was not displayed. The time
            # of an event that has not happened yet is the largest integer.
            if frame["Flags"] == 0 and frame["FrameCompleted"] < 2**62:
                yield frame


def rank(values, percent):
    """The value of a sorted list below which PERCENT % of the values are."""
    return values[max(0, (len(values) * percent + 99) // 100 - 1)]


def main():
    """Reads the standard input, prints the table."""
    frames = list(read_frames(sys.stdin))
    if not frames:
        sys.exit("framestats: no frame")
    if "--frames" in sys.argv[1:]:
        for frame in frames:
            total = (frame["FrameCompleted"] - frame["IntendedVsync"]) / 1e6
            late = "late" if frame["FrameCompleted"] > frame["FrameDeadline"] else "ok"
            print(f"frame {frame['FrameTimelineVsyncId']:>9} {total:8.1f} ms {late}")
    print(f"{'phase':24}{'median':>9}{'90 %':>9}{'max':>9}")
    for name, start, end in PHASES:
        values = sorted(frame[end] - frame[start] for frame in frames)
        print(f"{name:24}{rank(values, 50) / 1e6:9.1f}{rank(values, 90) / 1e6:9.1f}"
              f"{values[-1] / 1e6:9.1f}")
    late = sum(frame["FrameCompleted"] > frame["FrameDeadline"] for frame in frames)
    print(f"{len(frames)} frames, {late} after their deadline")


if __name__ == "__main__":
    main()
