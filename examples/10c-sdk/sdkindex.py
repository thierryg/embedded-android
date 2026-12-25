#!/usr/bin/env python3
"""sdkindex.py - list what the repository of the Android SDK offers, with its license.

The program reads the XML index that sdkmanager reads. It never downloads a package: most of
them are under a license that a person must read and accept first. sdkindex.sh is the same
program in bash.
"""
import argparse
import re
import sys
import urllib.request
import xml.etree.ElementTree as ET

BASE = "https://dl.google.com/android/repository/"
CHANNELS = ("stable", "beta", "dev", "canary")


def text(node, path):
    """Return the text of a child element, or an empty string."""
    return (node.findtext(path) or "").strip()


# [snippet:package]
def packages(xml, system):
    """Yield (path, revision, channel, size, license, url) for each package of the index."""
    root = ET.fromstring(xml)
    for package in root.iter("remotePackage"):
        revision = ".".join(text(package, f"revision/{part}") for part in ("major", "minor", "micro")
                            if text(package, f"revision/{part}"))
        if text(package, "revision/preview"):
            revision += "-rc" + text(package, "revision/preview")
        terms = package.find("uses-license")
        channel = int(package.find("channelRef").get("ref").split("-")[1])
        for archive in package.iter("archive"):
            host = text(archive, "host-os") + ":" + text(archive, "host-arch")
            if host in (":", system + ":", system + ":x64"):
                yield (package.get("path"), revision, channel, int(text(archive, "complete/size")),
                       "none" if terms is None else terms.get("ref"), text(archive, "complete/url"))
# [/snippet]


def main():
    """Read the options, get the index, and print one line per package."""
    p = argparse.ArgumentParser(usage="sdkindex.py [--index NAME] [--file XML] [--channel N] "
                                "[--os linux|macosx|windows] [--urls] [PATTERN]")
    p.add_argument("--index", default="repository2-4.xml",
                   help="other index, for example sys-img/android/sys-img2-4.xml")
    p.add_argument("--file", help="read this file instead of the server")
    p.add_argument("--channel", type=int, choices=range(4), default=0,
                   help="0 stable (default), 1 beta, 2 dev, 3 canary: this one and the ones before")
    p.add_argument("--os", default="linux", choices=("linux", "macosx", "windows"))
    p.add_argument("--urls", action="store_true", help="print the addresses too")
    p.add_argument("pattern", nargs="?", default="", help="regular expression for the path")
    opt = p.parse_args()
    if opt.file:
        xml = open(opt.file, "rb").read()
    else:
        with urllib.request.urlopen(BASE + opt.index, timeout=30) as reply:
            xml = reply.read()
    folder = BASE + opt.index[:opt.index.rfind("/") + 1]
    count = 0
    for path, revision, channel, size, terms, url in packages(xml, opt.os):
        if channel > opt.channel or not re.search(opt.pattern, path):
            continue
        count += 1
        print(f"{path:<46} {revision:<13} {CHANNELS[channel]:<7} {size / 1e6:9.1f} MB  {terms}")
        if opt.urls:
            print(f"    {folder}{url}")
    print(f"{count} packages")
    return 0 if count else 1


if __name__ == "__main__":
    sys.exit(main())
