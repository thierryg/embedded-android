#!/usr/bin/env python3
"""lockchain.py [FILE] - who blocks whom in a dump of the threads of ART.

FILE is a trace of /data/anr or a file of the dropbox (default: standard input). For each thread
that waits for a lock, print the chain of the owners down to the thread that really works, with
the first line of its stack: this last thread is the one to look at.
"""
import re
import sys

HEAD = re.compile(r'"(.*)".* tid=(\d+) (\w+)')
WAIT = re.compile(r'- waiting to lock <\w+> \(a ([^)]*)\) held by thread (\d+)')


def parse(lines):
    """Return {(process, tid): thread}; a file can contain the threads of several processes."""
    threads, process, thread = {}, 0, None
    for line in lines:
        if line.startswith("----- pid "):
            process = int(line.split()[2])
        head = HEAD.match(line)
        if head:
            thread = {"name": head[1], "state": head[3], "top": "", "lock": "", "owner": None}
            threads[process, int(head[2])] = thread
        elif not line.strip():
            thread = None
        elif thread:
            text = line.strip()
            if text.startswith("at ") and not thread["top"]:
                thread["top"] = text
            wait = WAIT.match(text)
            if wait:
                thread["lock"], thread["owner"] = wait[1], (process, int(wait[2]))
    return threads


# [snippet:chain]
def chain(threads, key):
    """Print a blocked thread, then the owner of its lock, until one that is not blocked."""
    seen = []
    while key in threads:
        thread, indent = threads[key], "  " * len(seen)
        if key in seen:
            print(f'{indent}"{thread["name"]}" again: DEADLOCK')
            return
        seen.append(key)
        if thread["owner"] is None:
            print(f'{indent}"{thread["name"]}" {thread["state"]} {thread["top"]}')
            return
        print(f'{indent}"{thread["name"]}" waits for {thread["lock"]}, held by')
        key = thread["owner"]
# [/snippet]


def main():
    """Print the chains of all the blocked threads that nobody else waits for, or all if none."""
    with open(sys.argv[1], errors="replace") if len(sys.argv) > 1 else sys.stdin as f:
        threads = parse(f)
    blocked = [k for k, t in threads.items() if t["owner"]]
    owners = {threads[k]["owner"] for k in blocked}
    for key in blocked:
        # The start of a chain; in a deadlock every thread is an owner, so take them all.
        if key not in owners or threads[threads[key]["owner"]]["owner"] == key:
            chain(threads, key)
    print(f"{len(threads)} threads, {len(blocked)} blocked")


if __name__ == "__main__":
    main()
