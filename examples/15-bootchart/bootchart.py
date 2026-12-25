#!/usr/bin/env python3
"""bootchart.py - read the files that init writes in /data/bootchart, and summarize the boot.

usage: bootchart.py DIRECTORY load [STEP]     CPU and disk use, one line per STEP seconds (0.5)
       bootchart.py DIRECTORY top [COUNT]     the processes that used the most CPU time (15)

Files: proc_stat.log, proc_ps.log and proc_diskstats.log are copies of /proc/stat, of all
/proc/PID/stat, and of /proc/diskstats, taken every 200 ms. Each copy starts with the
uptime in hundredths of a second and ends with an empty line.
"""
import os
import re
import sys

DISK = re.compile(r"(vd[a-z]|sd[a-z]|mmcblk\d|nvme\dn\d)$")     # whole disks, not partitions


def samples(directory, name):
    """Yield (time in 1/100 s, lines) for each copy stored in a file."""
    with open(os.path.join(directory, name), encoding="utf-8", errors="replace") as f:
        for block in f.read().split("\n\n"):
            lines = block.strip("\n").split("\n")
            if lines[0].strip().isdigit():
                yield int(lines[0]), lines[1:]


def cpu_times(lines):
    """Return (user, system, iowait, idle) in ticks from the first line of /proc/stat."""
    v = [int(x) for x in lines[0].split()[1:9]]
    return v[0] + v[1], v[2] + v[5] + v[6], v[4], v[3]


def disk_sectors(lines):
    """Return the sectors (512 bytes) read and written by the whole disks."""
    read = written = 0
    for line in lines:
        w = line.split()
        if len(w) > 9 and DISK.match(w[2]):
            read, written = read + int(w[5]), written + int(w[9])
    return read, written


def load(directory, step):
    """Print the use of the CPUs in percent and the throughput of the disks in MB/s."""
    disks = {date: disk_sectors(lines) for date, lines in samples(directory, "proc_diskstats.log")}
    print("  time  user   sys iowait  idle  read MB/s  write MB/s")
    before = None
    for date, lines in samples(directory, "proc_stat.log"):
        now = (date, cpu_times(lines), disks.get(date, before[2] if before else (0, 0)))
        if before is None:
            before = now
            continue
        if date - before[0] < step * 100:
            continue
        used = [b - a for a, b in zip(before[1], now[1])]
        total = sum(used) or 1
        seconds = (date - before[0]) / 100
        read, written = ((b - a) * 512 / 1e6 / seconds for a, b in zip(before[2], now[2]))
        print(f"{date / 100:6.2f}" + "".join(f"{100 * u / total:6.1f}" for u in used)
              + f"{read:11.1f}{written:12.1f}")
        before = now


def top(directory, count):
    """Print the processes by CPU time: the last sample of each process holds its total."""
    last = {}
    for _date, lines in samples(directory, "proc_ps.log"):
        for line in lines:
            match = re.match(r"(\d+) \((.*)\) (.*)$", line)
            if match:
                w = match.group(3).split()
                pid, start = int(match.group(1)), int(w[19])
                last[(pid, start)] = (int(w[11]) + int(w[12]), int(w[11]), int(w[12]), match.group(2))
    print("   cpu s  user   sys  start s    pid  process")
    order = sorted(last.items(), key=lambda item: (-item[1][0], item[0]))
    for (pid, start), (total, user, system, name) in order[:count]:
        print(f"{total / 100:8.2f}{user / 100:6.2f}{system / 100:6.2f}{start / 100:9.2f}{pid:7d}  {name}")


def main():
    """Execute the request of the command line."""
    if len(sys.argv) < 3 or sys.argv[2] not in ("load", "top"):
        sys.exit(__doc__.strip())
    if sys.argv[2] == "load":
        load(sys.argv[1], float(sys.argv[3]) if len(sys.argv) > 3 else 0.5)
    else:
        top(sys.argv[1], int(sys.argv[3]) if len(sys.argv) > 3 else 15)


main()
