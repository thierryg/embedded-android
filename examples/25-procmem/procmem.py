#!/usr/bin/env python3
"""procmem.py [-n COUNT] FILE - who uses the memory? FILE is the output of collect.sh.

First table: the processes with the largest PSS (default: 12), in megabytes.
Second table: the sums for each class of importance. The sum of the PSS is the real cost of the
processes; the sum of the RSS counts the shared pages several times.
"""
import argparse

CLASSES = [(-1000, "native"), (-900, "system"), (-700, "persistent"), (99, "foreground"),
           (200, "visible, perceptible"), (899, "service, home, previous"), (1001, "cached")]


def read(path):
    """Return the numbers of the system and the list of processes."""
    system, processes = {}, {}
    with open(path) as f:
        for line in f:
            words = line.split(None, 3)
            if words[0] == "system":
                system[words[1]] = int(words[2])
            elif words[0] == "process":
                processes[words[1]] = {"pid": words[1], "adj": int(words[2]), "name": words[3].strip()}
            else:
                processes[words[0]][words[1]] = int(words[2])
    for p in processes.values():
        p["Uss"] = p["Private_Clean"] + p["Private_Dirty"]
    return system, list(processes.values())


def mb(kilobytes):
    """Kilobytes to megabytes, with one decimal; integer arithmetic, as in the shell version."""
    tenths = (kilobytes * 10 + 512) // 1024
    return f"{tenths // 10}.{tenths % 10}"


def main():
    """Print both tables."""
    parser = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    parser.add_argument("-n", type=int, default=12, help="number of processes")
    parser.add_argument("file")
    args = parser.parse_args()
    system, processes = read(args.file)
    keys = ("Rss", "Pss", "Uss", "SwapPss")
    print(f'{"PID":>6} {"ADJ":>5} {"RSS":>7} {"PSS":>7} {"USS":>7} {"SWAP":>7}  NAME')
    for p in sorted(processes, key=lambda p: (-p["Pss"], int(p["pid"])))[:args.n]:
        numbers = " ".join(f"{mb(p[k]):>7}" for k in keys)
        print(f'{p["pid"]:>6} {p["adj"]:>5} {numbers}  {p["name"]}')
    print()
    print(f'{"CLASS":<24} {"COUNT":>5} {"RSS":>8} {"PSS":>8} {"USS":>8} {"SWAP":>8}')
    groups = [(name, []) for _, name in CLASSES]
    for p in processes:
        index = next(i for i, (limit, _) in enumerate(CLASSES) if p["adj"] <= limit)
        groups[index][1].append(p)
    for name, members in groups + [("total", processes)]:
        if members:
            sums = " ".join(f"{mb(sum(p[k] for p in members)):>8}" for k in keys)
            print(f"{name:<24} {len(members):>5} {sums}")
    print(f'\nMemTotal {mb(system["MemTotal"])}, MemAvailable {mb(system["MemAvailable"])}, '
          f'swap used {mb(system["SwapTotal"] - system["SwapFree"])}')


if __name__ == "__main__":
    main()
