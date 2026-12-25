#!/usr/bin/env python3
"""notice.py - which licenses are cited for the files of a partition of Android.

Usage: notice.py FILE...              FILE is a NOTICE.xml.gz of the device; count the files
       notice.py -l LICENSE FILE...   list the files that cite this license, and why

The build writes /<partition>/etc/NOTICE.xml.gz: one <file-name> element for each pair (installed
file, license text), and one <file-content> element for each different text. The license is found
here with a characteristic sentence. A result is a file to examine, not a legal conclusion: the
notice of a component may quote the licenses of things that are not in the product.
"""
import gzip
import re
import sys

KINDS = [
    ("Apache-2.0", r"Apache License,? Version 2\.0"),
    ("BSD", r"Redistribution and use in source and binary forms"),
    ("ISC-0BSD", r"Permission to use, copy, modify, and(/or)? distribute this software"),
    ("MIT", r"Permission is hereby granted, free of charge"),
    ("MPL", r"Mozilla Public License"),
    ("GPL-2.0", r"GNU GENERAL PUBLIC LICENSE Version 2,"),
    ("GPL-3.0", r"GNU GENERAL PUBLIC LICENSE Version 3,"),
    ("LGPL", r"GNU (LESSER|LIBRARY) GENERAL PUBLIC LICENSE Version"),
]
NAME = re.compile(r'<file-name contentId="(\w+)" lib="([^"]*)">(.*?)</file-name>')
TEXT = re.compile(r'<file-content contentId="(\w+)"><!\[CDATA\[(.*?)\]\]>', re.S)


def read(path):
    """Return {file: {license: set of components}} for one NOTICE.xml.gz."""
    data = gzip.open(path, "rt", encoding="utf-8", errors="replace").read()
    licenses = {}
    for number, text in TEXT.findall(data):
        text = re.sub(r"&#x[0-9A-F]+;|\s+", " ", text)      # the line breaks are entities
        text = re.sub(r" +", " ", text)
        licenses[number] = [name for name, pattern in KINDS if re.search(pattern, text)]
    files = {}
    for number, component, name in NAME.findall(data):
        found = files.setdefault(name, {})
        for kind in licenses.get(number, []):
            found.setdefault(kind, set()).add(component)
    return files


def main():
    """Read the command line, then count or list."""
    args, wanted = sys.argv[1:], None
    if args[:1] == ["-l"]:
        wanted, args = args[1], args[2:]
    rows = []
    for path in args:
        files = read(path)
        if wanted:
            for name in sorted(files):
                if wanted in files[name]:
                    print(name, ", ".join(sorted(files[name][wanted])))
            continue
        kinds = [k for k, _ in KINDS]
        partition = next(iter(files)).split("/")[1]
        counts = [sum(k in f for f in files.values()) for k in kinds]
        rows.append([partition, len(files)] + counts + [sum(not f for f in files.values())])
    if not wanted:
        print(" ".join("%10s" % h for h in ["partition", "files"] + [k for k, _ in KINDS] + ["other"]))
        for row in rows:
            print(" ".join("%10s" % c for c in row))


main()
