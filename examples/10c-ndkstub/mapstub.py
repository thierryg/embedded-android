#!/usr/bin/env python3
"""mapstub.py - make the source of a stub library from a .map.txt, as the NDK is made.

The build system of Android does the same with build/soong/cc/ndkstubgen: the output of
this program is identical, byte for byte. mapstub.sh is the same program in bash.
"""
import argparse
import sys

ARCHES = ("arm", "arm64", "riscv64", "x86", "x86_64")
# Names of versions that the tags may use, as in build/soong/android/api_levels.go
CODENAMES = {"G": 9, "I": 14, "J": 16, "J-MR1": 17, "J-MR2": 18, "K": 19, "L": 21, "L-MR1": 22,
             "M": 23, "N": 24, "N-MR1": 25, "O": 26, "O-MR1": 27, "P": 28, "Q": 29, "R": 30,
             "S": 31, "S-V2": 32, "Tiramisu": 33, "UpsideDownCake": 34, "VanillaIceCream": 35,
             "Baklava": 36, "CinnamonBun": 37, "CANARY": 10000, "current": 10000}


def fail(message):
    """Print an error and stop."""
    sys.exit(f"mapstub: {message}")


def level_of(text):
    """Convert the text of an API level, a number or a name, into a number."""
    if text.isdigit():
        return int(text)
    if text not in CODENAMES:
        fail(f"unknown API level: {text}")
    return CODENAMES[text]


# [snippet:filter]
def in_api(tags, arch, api, llndk):
    """Tell whether a symbol with these tags exists for this architecture and level."""
    arches = [t for t in tags if t in ARCHES]
    if arches and arch not in arches:
        return False
    level = {}
    for tag in tags:
        name, _, value = tag.partition("=")
        if value:
            level[name] = level_of(value)
    # introduced-arm64=N wins over introduced=N
    if api < level.get(f"introduced-{arch}", level.get("introduced", 0)):
        return False
    return not (llndk and api >= level.get("llndk-deprecated", 10001))


def wanted(tags, opt):
    """Tell whether a version block or a symbol belongs to the requested surface."""
    if "platform-only" in tags or "draft" in tags:
        return False
    modes = {t.split("-")[0] for t in tags if t.startswith("llndk")}
    modes |= {t for t in tags if t in ("apex", "systemapi")}
    if modes:
        if (opt.apex and "apex" in modes) or (opt.systemapi and "systemapi" in modes):
            return True
        if not (opt.llndk and "llndk" in modes):
            return False
    return in_api(tags, opt.arch, opt.api, opt.llndk)
# [/snippet]


def parse(path):
    """Yield (version, base, tags, symbols) for each block; symbols are (name, tags)."""
    block, visible, cpp = None, True, False
    for number, line in enumerate(open(path, encoding="utf-8"), 1):
        text, _, tags = line.partition("#")
        text, tags = text.strip(), tags.split()
        if not text:
            continue
        if text.startswith('extern "C++"'):
            cpp = True
        elif text.endswith("{"):
            block, visible = [text[:-1].strip(), "", tags, []], True
        elif block is None:
            fail(f"{path}:{number}: unexpected text at top level: {text}")
        elif text.startswith("}"):
            if not text.endswith(";"):
                fail(f"{path}:{number}: expected ; after the block")
            if cpp:
                cpp = False
                continue
            block[1] = text[1:-1].strip()
            yield block
            block = None
        elif cpp:
            continue
        elif ":" in text:
            visible = text.split(":")[0].strip() == "global"
        elif visible:
            if not text.endswith(";") or "*" in text:
                fail(f"{path}:{number}: not a symbol: {text}")
            block[3].append((text[:-1], tags))
    if block:
        fail(f"{path}: the last block is not closed")


def main():
    """Read the options, then write the three files that ndkstubgen writes."""
    p = argparse.ArgumentParser(usage="mapstub.py [--api N] [--arch ARCH] [--llndk] "
                                "[--apex] [--systemapi] [--no-ndk] MAP OUT")
    p.add_argument("--api", type=level_of, default=10000, help="API level, number or name")
    p.add_argument("--arch", choices=ARCHES, default="arm64")
    p.add_argument("--llndk", action="store_true", help="with the symbols of vendor code")
    p.add_argument("--apex", action="store_true", help="with the symbols of modules")
    p.add_argument("--systemapi", action="store_true", help="with the system API")
    p.add_argument("--no-ndk", action="store_true", help="without the public symbols")
    p.add_argument("map", help="file .map.txt")
    p.add_argument("out", help="base name: writes OUT.c, OUT.map, and OUT.list")
    opt = p.parse_args()
    source, script, listing = [], [], ["[abi_symbol_list]"]
    seen, twice = set(), set()
    for name, base, tags, symbols in parse(opt.map):
        if name.endswith(("_PRIVATE", "_PLATFORM")) or not wanted(tags, opt):
            continue
        kept = []
        for symbol, stags in symbols:
            surface = [t for t in stags if t.startswith("llndk") or t in ("apex", "systemapi")]
            if (opt.no_ndk and not surface) or not wanted(stags, opt):
                continue
            (twice if symbol in seen else seen).add(symbol)
            kept.append(symbol)
            weak = "__attribute__((weak)) " if "weak" in stags else ""
            source.append(f"{weak}int {symbol} = 0;" if "var" in stags else
                          f"{weak}void {symbol}() {{}}")
            listing.append(symbol)
        if kept:
            script += [f"{name} {{", "    global:"] + [f"        {s};" for s in kept]
            script.append("}" + (f" {base}" if base else "") + ";")
    if twice:
        fail("defined several times: " + ", ".join(sorted(twice)))
    for suffix, lines in ((".c", source), (".map", script), (".list", listing)):
        with open(opt.out + suffix, "w", encoding="utf-8") as f:
            f.write("".join(line + "\n" for line in lines))
    print(f"{len(listing) - 1} symbols")


if __name__ == "__main__":
    main()
