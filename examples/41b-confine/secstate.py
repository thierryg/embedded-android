#!/usr/bin/env python3
"""secstate.py - report the security state of a running Android device.

Usage: secstate.py [--save FILE]     take a snapshot of the device, then print the report
       secstate.py SNAPSHOT          report from a snapshot saved before

Sections: security modules, options of the kernel and sysctls compared with expected.txt,
namespaces per process, privileges, cgroups. secstate.sh prints the same report.
Environment: AA_ADB (see ../lib.sh); the device must allow root ("userdebug" build).
"""
import collections
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
KINDS = ('mnt', 'net', 'uts', 'cgroup', 'ipc', 'pid', 'time', 'user')


def take_snapshot():
    """Run snapshot.sh on the device, through the functions of lib.sh, and return its text."""
    script = '. ../lib.sh; push snapshot.sh; sh_root "sh $T/snapshot.sh; rm -f $T/snapshot.sh"'
    return subprocess.run(['bash', '-c', script], cwd=HERE, capture_output=True, text=True, check=True).stdout


def sections(text):
    """Split the snapshot: {name of the section: its lines}."""
    result, name = {}, None
    for line in text.splitlines():
        if re.fullmatch(r'#[a-z]+', line):
            name = line[1:]
            result[name] = []
        elif name:
            result[name].append(line)
    if 'end' not in result:
        sys.exit('secstate: the snapshot is not complete')
    return result


def modules(state, config):
    """The active security modules, and those that the kernel knows without containing them."""
    lines = state['lsm']
    active = lines[0].split(',')
    print('== security modules')
    print(f'active: {" ".join(active)}')
    order = config.get('CONFIG_LSM', '""').strip('"').split(',')
    print(f'in CONFIG_LSM, not in the kernel: {" ".join(m for m in order if m not in active)}')
    print(f'SELinux: {"enforcing" if lines[1] == "1" else "PERMISSIVE"}')
    print(f'SafeSetID: {lines[2] if len(lines) > 2 else 0} rules')


def compare(state, config):
    """Compare the options and the sysctls with the advice; print only the differences."""
    sysctl = {}
    for line in state['sysctl']:
        path, _, value = line.partition(':')
        sysctl[path.removeprefix('/proc/sys/').replace('/', '.')] = value
    for kind, title, values in (('config', 'options of the kernel', config), ('sysctl', 'sysctls', sysctl)):
        same, differ = 0, []
        for line in open(f'{HERE}/expected.txt'):
            if not line.startswith(kind + '|'):
                continue
            _, name, wanted, remark = line.rstrip('\n').split('|')
            value = values.get(name, 'n' if kind == 'config' else 'absent')
            if value in wanted.split(','):
                same += 1
            else:
                differ.append(f'{name.removeprefix("CONFIG_"):33} {value:>3}  {remark}')
        print(f'== {title}: {same} as advised, {len(differ)} different')
        print(*differ, sep='\n')


def namespaces(state):
    """Count the namespaces of each kind, and the processes in the most common one."""
    found = {kind: collections.Counter() for kind in KINDS}
    for line in state['namespaces']:
        if match := re.match(r'/proc/\d+/ns/(\w+) -> \w+:\[(\d+)\]', line):
            if match[1] in found:
                found[match[1]][match[2]] += 1
    print('== namespaces')
    for kind in KINDS:
        if found[kind]:
            count = found[kind]
            print(f'{kind:7} {len(count):3} different, {max(count.values())} of {sum(count.values())} processes in the first')
    print(f'not in the kernel: {" ".join(k for k in KINDS if not found[k])}')


def privileges(state):
    """Count the processes of user space by UID, capabilities and seccomp mode."""
    tasks = collections.defaultdict(dict)
    for line in state['status']:
        if match := re.match(r'/proc/(\d+)/status:(\w+):\s*(.*)', line):
            tasks[match[1]][match[2]] = match[3]
    users = [t for t in tasks.values() if 'VmSize' in t and len(t) == 5]    # threads of the kernel have none
    root = [t for t in users if t['Uid'].split()[0] == '0']
    full = sorted({t['Name'] for t in root if int(t['CapEff'], 16) == 0x1ffffffffff})
    print('== privileges')
    print(f'{len(users)} processes, {len(root)} as root, {sum(t["Seccomp"] == "2" for t in users)} with a seccomp filter, '
          f'{sum(int(t["CapEff"], 16) == 0 for t in users)} without capability')
    print(f'root with all the capabilities: {" ".join(full)}')


def cgroups(state):
    """Summarize the unified hierarchy: groups, frozen processes, memory and limits."""
    groups = collections.defaultdict(dict)
    for line in state['cgroups']:
        path, _, value = line.partition(':')
        directory, _, name = path.removeprefix('/sys/fs/cgroup/').rpartition('/')
        groups[directory][name] = value
    print('== cgroups')
    for top in ('system', 'apps'):
        mine = {d: g for d, g in groups.items() if d.startswith(top + '/')}
        memory = sum(int(g.get('memory.current', 0)) for g in mine.values()) // 1048576
        print(f'{top:7} {len({d.split("/")[1] for d in mine})} users, {len(mine)} groups, '
              f'{sum(g.get("cgroup.freeze") == "1" for g in mine.values())} frozen, {memory} MB')
    limited = [d for d, g in groups.items() if g.get('memory.max', 'max') != 'max']
    high = [d for d, g in groups.items() if g.get('memory.high', 'max') != 'max']
    print(f'memory.max set in {len(limited)} groups, memory.high in {len(high)}')


def main():
    """Take or read a snapshot and print the report."""
    args = sys.argv[1:]
    if args[:1] in (['-h'], ['--help']) or len(args) > 2 or (len(args) == 2 and args[0] != '--save'):
        sys.exit(__doc__)
    text = open(args[0]).read() if len(args) == 1 else take_snapshot()
    if len(args) == 2:
        open(args[1], 'w').write(text)
    state = sections(text)
    config = dict(line.split('=', 1) for line in state['config'] if line.startswith('CONFIG_'))
    modules(state, config)
    compare(state, config)
    namespaces(state)
    privileges(state)
    cgroups(state)


if __name__ == '__main__':
    main()
