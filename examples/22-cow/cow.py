#!/usr/bin/env python3
"""cow.py [-n LINES] - what the children of the zygote still share with it.

Reads the output of collect.sh on standard input. For each process, in kB:
  rss      pages present in memory
  pss      the same, each page divided by the number of processes that map it
  file     clean shared pages: code and data of files, shared with every user of the file
  zygote   dirty shared pages: written by the zygote before the fork, copied by nobody yet
  private  pages that belong to this process only
The last lines compare the sums. -n limits the number of children printed (default: all).
"""
import sys


# [parse]
def parse(lines):
    """Return one (pid, name, counters) for each process of the input."""
    processes = []
    for line in lines:
        words = line.split()
        if words[:1] == ["="]:
            processes.append((words[1], " ".join(words[3:]), {}))
        elif len(words) == 3 and words[2] == "kB":
            processes[-1][2][words[0].rstrip(":")] = int(words[1])
    return [p for p in processes if p[2].get("Rss")]


def columns(c):
    """Reduce the counters of the kernel to the five columns of the table."""
    return (c["Rss"], c["Pss"], c["Shared_Clean"], c["Shared_Dirty"],
            c["Private_Clean"] + c["Private_Dirty"])
# [/parse]


def main(arguments):
    """Print the table of the children, the largest first, then the totals."""
    limit = int(arguments[1]) if arguments[:1] == ["-n"] else None
    zygote, *children = parse(sys.stdin)
    children.sort(key=lambda p: (-p[2]["Rss"], int(p[0])))
    print(f"{'pid':>6} {'rss':>8} {'pss':>8} {'file':>8} {'zygote':>8} {'private':>8}  name")
    for pid, name, counters in [zygote, *children[:limit]]:
        print(f"{pid:>6}", *(f"{v:>8}" for v in columns(counters)), f" {name}")
    total = [sum(v) for v in zip(*(columns(p[2]) for p in children))]
    print(f"{len(children)} children: sum of rss {total[0] // 1024} MB, "
          f"sum of pss {total[1] // 1024} MB")
    print(f"pages of the zygote: {total[3] // 1024} MB seen by the children, "
          f"{zygote[2]['Shared_Dirty'] // 1024} MB in memory")


if __name__ == "__main__":
    main(sys.argv[1:])
