#!/usr/bin/env python3
"""boot_timeline.py - the timeline of the last boot, from what Android records by itself.

usage: boot_timeline.py GETPROP EVENTS       two files, or "-" for nothing
   GETPROP   output of "getprop": init leaves its dates in ro.boottime.*
   EVENTS    output of "logcat -d -b events -v monotonic": the framework logs boot_progress_*

Prints one line per milestone: date in seconds since the start of the kernel, time since
the previous milestone, and name. All dates come from CLOCK_BOOTTIME or CLOCK_MONOTONIC,
which are equal as long as the device has not slept.
"""
import re
import sys

STAGES = ("early-init", "init", "late-init", "early-fs", "fs", "post-fs", "late-fs",
          "post-fs-data", "zygote-start", "early-boot", "boot")
SERVICES = ("ueventd", "logd", "servicemanager", "vold", "apexd", "surfaceflinger", "bootanim", "zygote")
EVENTS = ("boot_progress_start", "boot_progress_preload_start", "boot_progress_preload_end",
          "boot_progress_system_run", "boot_progress_pms_start", "boot_progress_pms_ready",
          "boot_progress_ams_ready", "boot_progress_enable_screen", "sf_stop_bootanim",
          "wm_boot_animation_done", "uc_finish_user_unlocked_completed")


def read(path):
    """Return the lines of a file, or nothing for "-"."""
    if path == "-":
        return []
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read().splitlines()


# [snippet:properties]
def from_properties(lines):
    """Milestones of init: the stages, some services, and the end of the boot."""
    prop = dict(re.findall(r"^\[([^]]+)\]: \[([^]]*)\]", "\n".join(lines), re.M))
    found = []
    start = int(prop.get("ro.boottime.init", 0))
    if start:
        found.append((start, "init first stage"))
        selinux = start + int(prop.get("ro.boottime.init.first_stage", 0))
        found.append((selinux, "init SELinux stage"))
        found.append((selinux + int(prop.get("ro.boottime.init.selinux", 0)), "init second stage"))
    for name in STAGES:
        if "ro.boottime.event." + name in prop:
            found.append((int(prop["ro.boottime.event." + name]), "on " + name))
    for name in SERVICES:
        if "ro.boottime." + name in prop:
            found.append((int(prop["ro.boottime." + name]), "service " + name))
    if "ro.boottime.event.sys-boot-completed-set" in prop:
        found.append((int(prop["ro.boottime.event.sys-boot-completed-set"]), "sys.boot_completed=1"))
    return found
# [/snippet]


def from_events(lines):
    """Milestones of the framework, from the buffer "events" of the log."""
    found = []
    for line in lines:
        match = re.match(r"\s*(\d+)\.(\d+)\s.*?\sI ([a-z_]+) *: ", line)
        if match and match.group(3) in EVENTS:
            found.append((int(match.group(1)) * 10**9 + int(match.group(2).ljust(9, "0")), match.group(3)))
    return found


def main():
    """Merge both sources, sort them, and print the table."""
    if len(sys.argv) != 3:
        sys.exit(__doc__.strip())
    found = sorted(from_properties(read(sys.argv[1])) + from_events(read(sys.argv[2])))
    previous = 0
    for date, name in found:
        ms = date // 10**6
        print(f"{ms // 1000:4d}.{ms % 1000:03d}  +{ms - previous:5d} ms  {name}")
        previous = ms


main()
