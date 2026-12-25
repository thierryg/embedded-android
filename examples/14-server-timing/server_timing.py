#!/usr/bin/env python3
"""server_timing.py - where does system_server spend its time during the boot?

usage: server_timing.py LOG [COUNT]      LOG is the output of "logcat -d -v monotonic,uid"

system_server writes two lines for each step of its start, "NAME" and "NAME took to complete:
N ms". Steps are nested: StartServices contains startOtherServices, which contains hundreds of
others. The program rebuilds the nesting for each thread and prints the COUNT (15) longest steps
by their own time, without the time of the steps they contain:
   own ms, total ms, date of the end in seconds, M (main thread) or A (another one), name
A "?" after the own time means that the log no longer contains the start of the step: its
children are unknown, and the number is the total time.
"""
import re
import sys

LINE = re.compile(r"\s*(\d+\.\d+)\s+\S+\s+(\d+)\s+(\d+) [DV] (SystemServerTiming(?:Async)?): (.*)$")
END = re.compile(r"(.*) took to complete: (\d+)ms$")


# [snippet:steps]
def steps(lines):
    """Yield (own, total, date, thread, name, mark) for each step whose end is in the log."""
    stacks = {}                     # thread: list of [name, time spent in its children]
    for line in lines:
        match = LINE.match(line)
        if not match:
            continue
        date, pid, tid, _tag, text = match.groups()
        stack = stacks.setdefault((pid, tid), [])
        end = END.match(text)
        if not end:
            stack.append([text, 0])
            continue
        name, total = end.group(1), int(end.group(2))
        children, mark = 0, "?"
        if any(entry[0] == name for entry in stack):
            while stack[-1][0] != name:     # a step without an end: forget it
                stack.pop()
            children, mark = stack.pop()[1], " "
        if stack:
            stack[-1][1] += total
        yield max(total - children, 0), total, date, "M" if pid == tid else "A", name, mark
# [/snippet]


def main():
    """Read the log, sort the steps, print the longest ones."""
    if len(sys.argv) < 2:
        sys.exit(__doc__.strip())
    with open(sys.argv[1], encoding="utf-8", errors="replace") as f:
        found = list(steps(f))
    found.sort(key=lambda s: (-s[0], -s[1], float(s[2]), s[4]))
    print(" own ms  total ms    end s    step")
    for own, total, date, thread, name, mark in found[:int(sys.argv[2]) if len(sys.argv) > 2 else 15]:
        print(f"{own:7d}{mark} {total:8d} {date:>8}  {thread} {name}")


main()
