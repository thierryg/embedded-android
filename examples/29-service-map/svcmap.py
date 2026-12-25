#!/usr/bin/env python3
"""svcmap.py - who provides the services of a device? Reads the files of collect.sh.

Usage: svcmap.py summary MAP         processes, with the number of their services
       svcmap.py show MAP TEXT       services whose line contains TEXT
       svcmap.py diff MAP1 MAP2      what MAP2 removes (-), adds (+), and moves (*)
svcmap.sh does the same with awk.
"""
import sys


def read_map(path):
    """Returns {name: (interface, process, type)}."""
    services = {}
    with open(path, encoding="utf-8") as lines:
        for line in lines:
            fields = line.rstrip("\n").split("|")
            if len(fields) != 4:
                sys.exit(f"svcmap: bad line in {path}: {line.strip()}")
            services[fields[0]] = tuple(fields[1:])
    return services


def summary(services):
    """Prints the processes, those with the most services first."""
    count = {}
    for _, process, _ in services.values():
        count[process] = count.get(process, 0) + 1
    for process in sorted(count, key=lambda p: (-count[p], p)):
        print(f"{count[process]:5} {process}")
    print(f"{len(services):5} services, {len(count)} processes")


def show(services, text):
    """Prints the services that match, one field per line."""
    for name in sorted(services):
        interface, process, label = services[name]
        if text in "|".join((name, interface, process, label)):
            print(f"{name}\n    interface {interface or '-'}\n    process   {process}"
                  f"\n    type      {label or '-'}")


# [snippet:diff]
def diff(old, new):
    """Prints the differences; returns 1 if there are some, like diff(1)."""
    lines = []
    for name in sorted(old.keys() | new.keys()):
        if name not in new:
            lines.append(f"- {name} ({old[name][1]})")
        elif name not in old:
            lines.append(f"+ {name} ({new[name][1]})")
        elif old[name][1] != new[name][1]:
            lines.append(f"* {name}: {old[name][1]} -> {new[name][1]}")
    print("\n".join(lines + [f"{len(lines)} differences"]))
    return 1 if lines else 0
# [/snippet]


def main(args):
    """Runs one command."""
    if len(args) == 2 and args[0] == "summary":
        summary(read_map(args[1]))
    elif len(args) == 3 and args[0] == "show":
        show(read_map(args[1]), args[2])
    elif len(args) == 3 and args[0] == "diff":
        return diff(read_map(args[1]), read_map(args[2]))
    else:
        sys.exit(__doc__)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
