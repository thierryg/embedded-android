#!/usr/bin/env python3
"""who.py - ask questions to the SELinux policy of a device.

Usage: who.py who TARGET CLASS PERMISSION    the domains that may do it, and the line that says so
       who.py can SOURCE [TARGET]            what a domain may do, by target and class
       who.py never SOURCE TARGET CLASS PERMISSION    the "neverallow" rules that forbid it
       who.py type NAME                      the attributes of a type, or the types of an attribute
       who.py stats                          the size of the policy

The policy is made of the CIL files of $AA_WORK/sepolicy (fetch.sh copies them from the device).
With EXTRA_CIL=FILE, one more: the extra.cil of compile.sh, for a domain that the device has not.
Constraints (levels of the applications) and "allowxperm" are not evaluated.
who.sh does the same in bash.
"""
import os
import re
import sys

DIRECTORY = os.path.join(os.environ.get('AA_WORK', os.path.expanduser('~/android-lab')), 'sepolicy')


# [snippet:parse]
def parse(text):
    """Parse one CIL statement: nested lists of words, (allow a b (file (read write)))."""
    stack = [[]]
    for token in re.findall(r'[()]|"[^"]*"|[^\s()]+', text):
        if token == '(':
            stack.append([])
        elif token == ')':
            done = stack.pop()
            stack[-1].append(done)
        else:
            stack[-1].append(token)
    return stack[0][0]
# [/snippet]


class Policy:
    """Types, attributes, and allow rules of a set of CIL files."""

    def __init__(self):
        self.types, self.members, self.rules, self.never, self.count = {}, {}, [], [], {}
        self.cache, self.permissive = {}, set()
        with open(os.path.join(DIRECTORY, 'order')) as order:
            for name in order.read().split() + os.environ.get('EXTRA_CIL', '').split():
                self.read(os.path.join(DIRECTORY, name))

    def read(self, path):
        """Read one file. The comment ";;* lmx LINE FILE" gives the origin of the next statement."""
        origin = '-'
        with open(path) as lines:
            for line in lines:
                if line.startswith(';;* lm'):
                    words = line.split()
                    origin = f'{words[3]}:{words[2]}' if words[1] == 'lmx' else '-'
                if not line.startswith('('):
                    continue
                keyword = line[1:].split(None, 1)[0].rstrip(')')
                self.count[keyword] = self.count.get(keyword, 0) + 1
                if keyword == 'type':
                    self.types[parse(line)[1]] = True
                elif keyword == 'typeattributeset':
                    _, name, expression = parse(line)
                    self.members.setdefault(name, []).append(expression)
                elif keyword == 'typepermissive':
                    self.permissive.add(parse(line)[1])
                elif keyword in ('allow', 'neverallow'):
                    _, source, target, (group, permissions) = parse(line)
                    rules = self.rules if keyword == 'allow' else self.never
                    rules.append((source, target, group, permissions, origin))

    # [snippet:evaluate]
    def expand(self, expression):
        """Return the set of types of an expression: a name, a list, (and..) (or..) (not..) (all)."""
        if isinstance(expression, str):
            if expression in self.members:
                if expression not in self.cache:
                    self.cache[expression] = set().union(*map(self.expand, self.members[expression]))
                return self.cache[expression]
            return {expression} if expression in self.types else set()
        head = expression[0] if expression else ''
        if head == 'and':
            return self.expand(expression[1]) & self.expand(expression[2])
        if head == 'not':
            return set(self.types) - self.expand(expression[1])
        if head == 'all':
            return set(self.types)
        return set().union(*map(self.expand, expression[1:] if head == 'or' else expression))
    # [/snippet]


def short(name):
    """Remove the version that the vendor policy adds to the public types: init_202604 is init."""
    return re.sub(r'_20[0-9]{4}$', '', name)


def show(rows):
    """Print rows once, sorted, in aligned columns."""
    rows = sorted(set(rows))
    widths = [max(map(len, column)) for column in zip(*rows)]
    for row in rows:
        print('  '.join(value.ljust(width) for value, width in zip(row, widths)).rstrip())
    print(f'{len(rows)} lines')


def main(args):
    """Answer one question."""
    command = args[0] if args else ''
    if (command, len(args)) not in (('who', 4), ('can', 2), ('can', 3), ('never', 5), ('type', 2), ('stats', 1)):
        sys.exit(__doc__)
    policy = Policy()
    if command != 'stats' and args[1] not in policy.types and args[1] not in policy.members:
        sys.exit(f'who: {args[1]} is neither a type nor an attribute')
    rows = []
    # [snippet:who]
    if command == 'who':
        _, wanted, group, permission = args
        for source, target, rule_group, permissions, origin in policy.rules:
            if rule_group != group or permission not in permissions:
                continue
            if target == 'self':
                if wanted in policy.expand(source):
                    rows.append((wanted, f'{short(source)} self', origin))
            elif wanted in policy.expand(target):
                rows += [(domain, f'{short(source)} {short(target)}', origin) for domain in policy.expand(source)]
    # [/snippet]
    elif command == 'can':
        for source, target, group, permissions, origin in policy.rules:
            if args[1] in policy.expand(source):
                if len(args) == 2 or target == args[2] or args[2] in policy.expand(target):
                    rows.append((short(target), group, origin, ' '.join(permissions)))
    elif command == 'never':
        _, domain, wanted, group, permission = args
        for source, target, rule_group, permissions, origin in policy.never:
            if rule_group == group and permission in permissions and domain in policy.expand(source) and \
                    (wanted == domain if target == 'self' else wanted in policy.expand(target)):
                rows.append((origin, f'neverallow {short(source)} {short(target)}:{group}'))
    elif command == 'type':
        if args[1] in policy.types:
            rows = [(name,) for name in policy.members
                    if args[1] in policy.expand(name) and not re.search(r'typeattr_|_20[0-9]{4}$', name)]
        else:
            rows = [(name,) for name in policy.expand(args[1])]
    else:
        named = [name for name in policy.members if not re.search(r'typeattr_|_20[0-9]{4}$', name)]
        for name, value in [('types', len(policy.types)), ('named attributes', len(named)),
                            ('domains', len(policy.expand('domain'))),
                            ('domains of applications', len(policy.expand('appdomain')))] + \
                [(f'{word} statements', policy.count.get(word, 0)) for word in
                 ('allow', 'allowx', 'neverallow', 'neverallowx', 'dontaudit', 'typetransition', 'genfscon')]:
            print(f'{value:7} {name}')
        print(f'{len(policy.permissive):7} permissive domains: {" ".join(sorted(policy.permissive))}')
        return
    if not rows:
        sys.exit('nothing')
    show(rows)


main(sys.argv[1:])
