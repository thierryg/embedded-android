#!/usr/bin/env python3
"""bootanim.py - pack or check a boot animation (bootanim.sh is the same tool in bash).

  bootanim.py pack DIRECTORY FILE.zip   directory with desc.txt and the parts, to an archive
  bootanim.py check FILE.zip            find what /system/bin/bootanimation would refuse

The rules are those of frameworks/base/cmds/bootanimation/BootAnimation.cpp. The program never
prints them on the screen: a file that breaks one gives a black screen or a missing part.
"""
import os
import re
import struct
import sys
import zipfile

# [snippet:desc]
FIRST = re.compile(r"(\d+) (\d+) (\d+)( \d+)?$")  # WIDTH HEIGHT FPS [PROGRESS]
PART = re.compile(r"([pcf]) (\d+) (\d+) (\S+)")   # TYPE COUNT PAUSE PATH [FADE] [#COLOR] [CLOCK]
OTHER = re.compile(r"(dynamic_colors|device_colors) ")
# [/snippet]


def pack(directory, output):
    """Writes the archive: desc.txt first, then the files of each part, sorted, not compressed."""
    names = ["desc.txt"]
    for part in sorted(os.listdir(directory)):
        if os.path.isdir(os.path.join(directory, part)):
            names += [f"{part}/{name}" for name in sorted(os.listdir(os.path.join(directory, part)))]
    with zipfile.ZipFile(output, "w", zipfile.ZIP_STORED) as archive:
        for name in names:
            archive.write(os.path.join(directory, name), name)
    print(f"{len(names)} files packed")


def png_size(data):
    """Width and height of a PNG image, or None."""
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return "%dx%d" % struct.unpack(">II", data[16:24])


def check(path):
    """Prints the parts and the errors; returns the number of errors."""
    errors = []
    archive = zipfile.ZipFile(path)
    names = archive.namelist()
    for info in archive.infolist():
        if info.compress_type != zipfile.ZIP_STORED and not info.is_dir() and info.filename != "desc.txt":
            errors.append(f"{info.filename}: compressed, it will be ignored")
    if "desc.txt" not in names:
        print("error: no desc.txt")
        return 1
    text = archive.read("desc.txt").decode()
    if not text.endswith("\n"):
        errors.append("desc.txt: the last line has no end of line, it will be ignored")
    size, fps, total = "", 0, 0
    for number, line in enumerate(text.splitlines(), 1):
        first, part = FIRST.match(line), PART.match(line)
        if first:
            size, fps = f"{first[1]}x{first[2]}", int(first[3])
            print(f"{size}, {fps} frames per second")
        elif part and size:
            kind, count, pause, name = part.groups()
            files = [f for f in names if f.rpartition("/")[0] == name and not f.endswith("/")]
            frames = [f for f in files if not f.endswith(("/trim.txt", "/audio.wav"))]
            if not frames:
                errors.append(f"{name}: no frame")
            if f"{name}/trim.txt" not in files:
                for frame in frames:
                    found = png_size(archive.read(frame))
                    if found != size:
                        errors.append(f"{frame}: {found or 'not PNG'}, not {size}")
            if frames != sorted(frames):
                errors.append(f"{name}: the frames are not in the order of their names")
            times = {"0": "until the end of the boot", "1": "once"}.get(count, f"{count} times")
            print(f"part {name}: type {kind}, {len(frames)} frames, {times}, pause {pause}")
            total += len(frames)
        elif line and not OTHER.match(line):
            errors.append(f"desc.txt line {number}: not understood")
    for error in errors:
        print(f"error: {error}")
    print(f"{total} frames, {len(errors)} errors")
    return len(errors)


def main():
    """Reads the command line."""
    arguments = sys.argv[1:]
    if len(arguments) == 3 and arguments[0] == "pack":
        pack(arguments[1], arguments[2])
        return 0
    if len(arguments) == 2 and arguments[0] == "check":
        return 1 if check(arguments[1]) else 0
    print("usage: bootanim pack DIRECTORY FILE.zip | check FILE.zip", file=sys.stderr)
    return 2


if __name__ == "__main__":
    sys.exit(main())
