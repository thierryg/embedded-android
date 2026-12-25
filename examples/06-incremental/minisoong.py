#!/usr/bin/env python3
"""minisoong.py - the stages of an incremental build of Android, in one page.

Usage: minisoong.py DIRECTORY [TARGET...]

DIRECTORY contains mini.bp. The analysis reads it and writes out/build.ninja; it also writes
out/build.ninja.used, the list of all that it has read: files, environment variables, globs.
The next time, the analysis runs again only if one of them has changed. Then ninja compares
the files and executes the steps that are out of date. EXTRA_CFLAGS is added to the flags of
the compiler. NINJA selects another executor.
"""
import glob
import hashlib
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


# [snippet:used]
used = {}                               # what the analysis has read: "kind name" -> value


def value(key):
    """Return the present value of an input of the analysis: file, env or glob."""
    kind, name = key.split(" ", 1)
    if kind == "file":
        with open(name, "rb") as f:
            return hashlib.sha256(f.read()).hexdigest()
    if kind == "env":
        return os.environ.get(name, "")
    return " ".join(sorted(glob.glob(name)))


def read(kind, name):
    """Return the value of an input, and note that the analysis depends on it."""
    key = f"{kind} {name}"
    used[key] = value(key)
    return used[key]


def reason():
    """Say why the analysis must run; return None if its last result is still good."""
    if not os.path.exists("out/build.ninja"):
        return "there is no out/build.ninja"
    with open("out/build.ninja.used", encoding="utf-8") as f:
        for line in f:
            key, old = line.rstrip("\n").split("\t")
            if value(key) != old:
                return f"{key} has changed"
    return None
# [/snippet]


def parse(path):
    """Return the modules of a blueprint file: a list of dictionaries."""
    read("file", path)
    modules = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            if start := re.match(r"(\w+) \{", line):
                modules.append({"type": start[1], "srcs": [], "shared_libs": []})
            elif prop := re.match(r"\s+(\w+): (.*),$", line):
                strings = re.findall(r'"([^"]*)"', prop[2])
                modules[-1][prop[1]] = strings if prop[2][0] == "[" else strings[0]
    return modules


# [snippet:analysis]
def analyze():
    """Turn the modules into the steps of out/build.ninja."""
    out = ["# written by minisoong, do not edit", "cflags = " + read("env", "EXTRA_CFLAGS")]
    with open(HERE + "/rules.ninja", encoding="utf-8") as f:
        out += f.read().splitlines()
    for module in parse("mini.bp"):
        name, objects = module["name"], []
        for pattern in module["srcs"]:
            for source in read("glob", pattern).split():
                objects.append(f"out/obj/{name}/{source.removesuffix('.c')}.o")
                out.append(f"build {objects[-1]}: cc {source}")
        if module["type"] == "cc_library_shared":
            out += [f"build out/{name}.so: ld_shared {' '.join(objects)}",
                    f"  soname = {name}.so",
                    f"build out/{name}.so.toc: toc out/{name}.so"]
        else:
            libs = [f"out/{lib}.so" for lib in module["shared_libs"]]
            tocs = " ".join(lib + ".toc" for lib in libs)
            out += [f"build out/{name}: ld {' '.join(objects)} | {tocs} || {' '.join(libs)}",
                    f"  libs = {' '.join(libs)}"]
    os.makedirs("out", exist_ok=True)
    with open("out/build.ninja", "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    with open("out/build.ninja.used", "w", encoding="utf-8") as f:
        f.writelines(f"{key}\t{val}\n" for key, val in used.items())
# [/snippet]


def main():
    """Run the analysis if it is needed, then the executor."""
    if len(sys.argv) < 2:
        sys.exit("Usage: minisoong.py DIRECTORY [TARGET...]")
    os.chdir(sys.argv[1])
    why = reason()
    print("analysis:", why or "nothing to do", flush=True)
    if why:
        analyze()
    os.environ["NINJA_STATUS"] = "step: "
    ninja = os.environ.get("NINJA", "ninja").split()
    sys.exit(subprocess.call(ninja + ["-f", "out/build.ninja"] + sys.argv[2:]))


if __name__ == "__main__":
    main()
