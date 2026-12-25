#!/usr/bin/env python3
"""initrc.py - read a tree of init scripts in the order of init, and answer questions.

usage: initrc.py ROOT trigger NAME      the commands of "on NAME", in the order of execution
       initrc.py ROOT services [CLASS]  the services: name, user, class, options, program
       initrc.py ROOT sockets           the sockets that init creates in /dev/socket
       initrc.py ROOT waits             the commands that make init wait

ROOT holds a copy of the .rc files with their absolute paths: ROOT/system/etc/init/hw/init.rc...
The order is the one of the README of system/core/init: init.rc and its imports, then the
directories of system, system_ext, vendor, odm, product. The scripts of the APEXes come last here;
init reads them when it executes "perform_apex_config". Conditions on properties are printed,
not evaluated.
"""
import os
import re
import sys

PARTITIONS = ("system", "system_ext", "vendor", "odm", "product")
SDK = 37
WAITS = ("exec", "exec_start", "wait", "wait_for_prop", "mount_all", "perform_apex_config")


class Scripts:
    """All sections of the scripts: actions and services, in the order of init."""

    def __init__(self, root):
        self.root = root
        self.actions = []       # (trigger, file, line, [commands])
        self.services = []      # (name, file, [arguments], [options])
        self.done = set()
        self.load("/system/etc/init/hw/init.rc")
        for partition in PARTITIONS:
            self.directory(f"/{partition}/etc/init")
        apex = os.path.join(root, "apex")
        for name in sorted(os.listdir(apex)) if os.path.isdir(apex) else []:
            self.directory(f"/apex/{name}/etc")

    def directory(self, path):
        """Load the .rc files of a directory, in alphabetical order."""
        real = self.root + path
        best = {}               # an APEX may hold NAME.rc and NAME.35rc: the highest level <= SDK wins
        for name in sorted(os.listdir(real)) if os.path.isdir(real) else []:
            match = re.fullmatch(r"(.*)\.(\d*)rc", name)
            if match and int(match.group(2) or 0) <= SDK:
                level, base = int(match.group(2) or 0), match.group(1)
                if base not in best or level > best[base][0]:
                    best[base] = (level, name)
        for name in sorted(name for _level, name in best.values()):
            self.load(f"{path}/{name}")

    def load(self, path):
        """Parse one file, then its imports, as init does."""
        if path in self.done or not os.path.isfile(self.root + path):
            return
        self.done.add(path)
        imports, section, pending, first = [], None, [], 0
        with open(self.root + path, encoding="utf-8", errors="replace") as f:
            for number, line in enumerate(f, 1):
                words = line.split()
                for i, word in enumerate(words):
                    if word.startswith("#"):        # a comment runs to the end of the line
                        words = words[:i]
                        break
                first = first or number
                if words and words[-1] == "\\":      # the command continues on the next line
                    pending += words[:-1]
                    continue
                words, number = pending + words, first
                pending, first = [], 0
                if not words:
                    continue
                if words[0] == "import":
                    imports.append(words[1])
                    section = None
                elif words[0] == "on":
                    section = []
                    self.actions.append((" ".join(words[1:]), path, number, section))
                elif words[0] == "service":
                    section = []
                    self.services.append((words[1], path, words[2:], section))
                elif section is not None:
                    section.append(" ".join(words))
        for name in imports:
            self.load(self.expand(name))

    def expand(self, name):
        """Replace the properties of an import: only the ones that every device needs."""
        values = {"ro.zygote": "zygote64", "ro.hardware": "cutf_cvm"}
        return re.sub(r"\$\{([^}:]+)[^}]*\}", lambda m: values.get(m.group(1), ""), name)

    def trigger(self, name):
        """Print what "on NAME" does, and under which conditions."""
        for trigger, path, number, commands in self.actions:
            events = [t.strip() for t in trigger.split("&&")]
            if name in events:
                events.remove(name)
                condition = f"   if {' && '.join(events)}" if events else ""
                print(f"{path}:{number}{condition}")
                for command in commands:
                    print("   ", command)

    def list_services(self, wanted):
        """Print a table of the services, or of one class."""
        for name, _path, command, options in sorted(self.services):
            value = {o.split()[0]: o.split()[1:] for o in options}
            classes = value.get("class", ["default"])
            if wanted and wanted not in classes:
                continue
            flags = [f for f in ("disabled", "oneshot", "critical", "updatable", "override") if f in value]
            print(f"{name:32.32} {value.get('user', ['root'])[0]:14.14} {','.join(classes):18.18} "
                  f"{','.join(flags) or '-':17.17} {command[0]}")

    def list_sockets(self):
        """Print the sockets: name, type, mode, owner, group, service."""
        lines = []
        for name, _path, _command, options in self.services:
            for option in options:
                word = option.split()
                if word[0] == "socket":
                    owner = word[4] if len(word) > 4 else "root"
                    group = word[5] if len(word) > 5 else "root"
                    lines.append(f"{word[1]:28} {word[2]:15} {word[3]:5} {owner:10} {group:10} {name}")
        print("\n".join(sorted(set(lines))))

    def list_waits(self):
        """Print the commands during which init executes nothing else."""
        for trigger, path, number, commands in self.actions:
            for command in commands:
                if command.split()[0] in WAITS:
                    print(f"{trigger.split(' ')[0]:16.16} {os.path.basename(path)}:{number}  {command}")


def main():
    """Load the scripts and execute the request."""
    if len(sys.argv) < 3 or sys.argv[2] not in ("trigger", "services", "sockets", "waits"):
        sys.exit(__doc__.strip())
    scripts = Scripts(sys.argv[1].rstrip("/"))
    request = sys.argv[2]
    if request == "trigger":
        scripts.trigger(sys.argv[3])
    elif request == "services":
        scripts.list_services(sys.argv[3] if len(sys.argv) > 3 else "")
    elif request == "sockets":
        scripts.list_sockets()
    else:
        scripts.list_waits()


main()
