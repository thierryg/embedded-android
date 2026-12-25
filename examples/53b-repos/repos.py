#!/usr/bin/env python3
"""repos.py - list, count, and compare the git repositories of Android.

Usage: repos.py fetch server FILE           save the names of all the public repositories
       repos.py fetch REPO:BRANCH FILE      save a manifest: platform/manifest:android-latest-release
       repos.py groups FILE [DEPTH]         count the repositories by directory (default depth: 2)
       repos.py only A B                    names that are in A and not in B
       repos.py compare A B                 the same in both directions, counted by directory
       repos.py cover SERVER MANIFEST...    what each manifest adds, and what no manifest uses
       repos.py appendix MANIFEST SERVER TEMPLATE GROUPS    the complete list, in Markdown

FILE, A, and B are either a manifest of `repo`, or the list of a server, one name per line.
repos.sh does the same in bash.
"""
import base64
import collections
import os
import sys
import urllib.request
import xml.etree.ElementTree as ElementTree

SERVER = 'https://android.googlesource.com'


# [snippet:load]
def projects(file):
    """Read a manifest or a server list. Return the pairs (path in the tree, name on the server)."""
    with open(file, encoding='utf-8') as stream:
        text = stream.read()
    if not text.startswith('<'):
        return [(name, name) for name in text.split()]
    found = ElementTree.fromstring(text.encode()).iter('project')
    return [(p.get('path') or p.get('name'), p.get('name')) for p in found]
# [/snippet]


def names(file):
    """Return the set of the names of a file. A repository may have several places in a tree."""
    return {name for _, name in projects(file)}


# [snippet:fetch]
def fetch(what, file):
    """Save the list of the server, or the manifest REPO:BRANCH."""
    if what == 'server':
        url = f'{SERVER}/?format=TEXT'
    else:
        repository, branch = what.split(':')
        url = f'{SERVER}/{repository}/+/refs/heads/{branch}/default.xml?format=TEXT'
    with urllib.request.urlopen(url, timeout=120) as reply:
        data = reply.read()
    if what != 'server':                    # gitiles sends the content of a file in base64
        data = base64.b64decode(data)
    with open(file, 'wb') as stream:
        stream.write(data)
    print(f'{len(names(file))} repositories in {os.path.basename(file)}')
# [/snippet]


def directory(name, depth):
    """Return the first components of a name, without its last one."""
    parts = name.split('/')
    return '/'.join(parts[:min(depth, max(len(parts) - 1, 1))])


def ranking(selected, depth, limit=None):
    """Print the number of names by directory, the largest first."""
    count = collections.Counter(directory(name, depth) for name in selected)
    for group, number in sorted(count.items(), key=lambda item: (-item[1], item[0]))[:limit]:
        print(f'{number:6} {group}')


def groups(file, depth='2'):
    """Count the repositories of a file."""
    selected = names(file)
    print(f'{len(selected):6} repositories')
    ranking(selected, int(depth))


def only(a, b):
    """Print the names of A that are not in B."""
    print('\n'.join(sorted(names(a) - names(b))))


def compare(a, b):
    """Count what two files have in common, and what each one has alone."""
    first, second = names(a), names(b)
    print(f'{len(first & second):6} in both')
    for file, alone in ((a, first - second), (b, second - first)):
        print(f'{len(alone):6} only in {os.path.basename(file)}')
        ranking(alone, 2, 10)


# [snippet:cover]
def cover(server, *manifests):
    """Say how many repositories of the server are used by at least one manifest."""
    left = names(server)
    for file in manifests:
        used = names(file)
        print(f'{len(used):6} {len(used & left):6} new  {os.path.basename(file)}')
        left -= used
    print(f'{len(left):6} repositories in no manifest')
# [/snippet]


def paragraph(title, sentence, items):
    """Print one group of the appendix: a title, a sentence, and the list in small type."""
    print(f'**{title}: {len(items)}.** {sentence}'.rstrip())
    print('\n```{=latex}\n\\nopagebreak\\begingroup\\sffamily\\scriptsize\\raggedright'
          '\\hyphenpenalty=10000\\exhyphenpenalty=10000\n```\n')
    print(', '.join(items))
    print('\n```{=latex}\n\\par\\endgroup\\medskip\n```\n')


def tree_groups(manifest, sentences):
    """Print the projects of a manifest by top-level directory of the tree."""
    found = collections.defaultdict(list)
    for path, name in sorted(projects(manifest)):
        top, _, rest = path.partition('/')
        shown = rest or path
        if name not in (path, f'platform/{path}'):      # the path does not tell the name
            shown += f' ({name})'
        found[top if rest else '.'].append(shown)
    for group in [g for g in sentences if g in found] + sorted(found.keys() - sentences.keys()):
        title = 'At the first level' if group == '.' else f'`{group}/`'
        paragraph(title, sentences.get(group, ''), found[group])


def server_groups(rest, sentences):
    """Print the other repositories of the server, each one in the longest prefix that matches."""
    found = collections.defaultdict(list)
    for name in sorted(rest):
        group = name
        while group and group not in sentences:
            group = group.rpartition('/')[0]
        found[group or 'other'].append(name[len(group) + 1:] or name if group else name)
    for group in [g for g in sentences if g in found]:
        title = 'Other names' if group == 'other' else f'`{group}/`'
        paragraph(title, sentences[group], found[group])


def appendix(manifest, server, template, groups_file):
    """Fill the template of the appendix. GROUPS has lines `tree|DIR|SENTENCE`, `server|PREFIX|...`."""
    sentences = {'tree': {}, 'server': {}}
    with open(groups_file, encoding='utf-8') as stream:
        for line in stream:
            if not line.startswith('#'):
                kind, group, sentence = line.rstrip('\n').split('|')
                sentences[kind][group] = sentence
    rest = names(server) - names(manifest)
    values = {'@projects@': len(projects(manifest)), '@server@': len(names(server)),
              '@rest@': len(rest)}
    with open(template, encoding='utf-8') as stream:
        for line in stream:
            if line == '@tree-groups@\n':
                tree_groups(manifest, sentences['tree'])
            elif line == '@server-groups@\n':
                server_groups(rest, sentences['server'])
            else:
                for key, value in values.items():
                    line = line.replace(key, str(value))
                print(line, end='')


def main():
    """Call the function of the first argument."""
    commands = {'fetch': (fetch, 2, 2), 'groups': (groups, 1, 2), 'only': (only, 2, 2),
                'compare': (compare, 2, 2), 'cover': (cover, 2, 99), 'appendix': (appendix, 4, 4)}
    function, least, most = commands.get(sys.argv[1] if len(sys.argv) > 1 else '', (None, 0, 0))
    if not function or not least <= len(sys.argv) - 2 <= most:
        sys.exit(__doc__.strip())
    function(*sys.argv[2:])


if __name__ == '__main__':
    main()
