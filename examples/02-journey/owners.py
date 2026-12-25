#!/usr/bin/env python3
"""owners.py - which partition owns the programs that run on an Android device.

Usage: owners.py [-l] FILE        FILE is the output of snapshot.sh; -l lists the programs

A partition has an owner: Google and the AOSP for /system, the silicon vendor and the board
for /vendor. The program of an APEX module, /apex/NAME/bin/x, belongs to the partition that
contains the file NAME.apex. Output: programs, processes and SELinux domains per partition.
"""
import re
import sys


def owner(exe, modules):
    """Return the partition of an executable, and True when it comes from an APEX."""
    first = exe.split("/")[1]
    if first != "apex":
        return first, False
    return modules.get(exe.split("/")[2], "?"), True


def read(path):
    """Return the processes [pid, parent, uid, domain, exe] and the map module -> partition."""
    processes, modules = [], {}
    for line in open(path):
        if line.startswith("<apex-info "):
            fields = dict(re.findall(r'(\w+)="([^"]*)"', line))
            modules[fields["moduleName"]] = fields["preinstalledModulePath"].split("/")[1]
        else:
            pid, parent, uid, context, exe = line.split()
            processes.append([pid, parent, uid, context.split(":")[2], exe])
    return processes, modules


def main():
    """Read the snapshot and print the tables."""
    listing = sys.argv[1:2] == ["-l"]
    processes, modules = read(sys.argv[2 if listing else 1])
    table, programs = {}, {}
    for _, _, _, domain, exe in processes:
        part, apex = owner(exe, modules)
        for key in (part, "all"):
            row = table.setdefault(key, [set(), set(), 0, set()])
            row[0].add(exe)
            row[1].add(exe) if apex else None
            row[2] += 1
            row[3].add(domain)
        programs[part, exe] = programs.get((part, exe), 0) + 1
    if listing:
        for (part, exe), count in sorted(programs.items()):
            print("%-10s %3d %s" % (part, count, exe))
        return
    print("%-10s %8s %8s %9s %8s" % ("partition", "programs", "in APEX", "processes", "domains"))
    for part in sorted(table, key=lambda p: (p == "all", p)):
        exes, apex, count, domains = table[part]
        print("%-10s %8d %8d %9d %8d" % (part, len(exes), len(apex), count, len(domains)))


main()
