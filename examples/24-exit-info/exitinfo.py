#!/usr/bin/env python3
"""exitinfo.py [-l] [FILE] - why did the processes of the applications end?

FILE is the output of "dumpsys activity exit-info" (default: standard input).
  default  number of ends for each reason, and the packages concerned
  -l       one line per end, the most recent first: time, process, importance, memory, reason
"""
import re
import sys

START = re.compile(r"^\s+timestamp=(\S+ \S+) pid=(\d+)")
FIELDS = re.compile(r"process=(\S+) reason=\d+ \((.*)\) subreason=\d+ \((.*)\) status=(-?\d+)")
MEMORY = re.compile(r"importance=(\d+) pss=\S+ rss=(\S+)")


def parse(lines):
    """Return a list of dictionaries, one for each ApplicationExitInfo."""
    ends = []
    for line in lines:
        start, fields, memory = START.match(line), FIELDS.search(line), MEMORY.search(line)
        if start:
            ends.append({"time": start[1].split(".")[0], "pid": start[2]})
        elif fields and ends:
            detail = "" if fields[3] == "UNKNOWN" else f" ({fields[3]})"
            ends[-1].update(process=fields[1], reason=fields[2] + detail)
        elif memory and ends:
            ends[-1].update(importance=memory[1], rss=memory[2])
    return [e for e in ends if "reason" in e]


def main():
    """Print the list or the summary."""
    args = [a for a in sys.argv[1:] if a != "-l"]
    with open(args[0]) if args else sys.stdin as f:
        ends = parse(f)
    if "-l" in sys.argv:
        for e in sorted(ends, key=lambda e: (e["time"], int(e["pid"])), reverse=True):
            print(f'{e["time"]}  {e["process"]:<36} {e["importance"]:>4} {e["rss"]:>7}  {e["reason"]}')
        return
    reasons = {}
    for e in ends:
        reasons.setdefault(e["reason"], []).append(e["process"].split(":")[0])
    for reason, names in sorted(reasons.items(), key=lambda r: (-len(r[1]), r[0])):
        print(f"{len(names):4}  {reason}: {' '.join(sorted(set(names))[:4])}")
    print(f"{len(ends):4}  ends")


if __name__ == "__main__":
    main()
