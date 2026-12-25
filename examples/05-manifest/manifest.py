#!/usr/bin/env python3
"""manifest.py - read a repo manifest, and fetch one directory of AOSP without repo.

Usage: manifest.py summary FILE           projects, top directories, and groups
       manifest.py find FILE PATH         the git project, revision, and URL behind PATH
       manifest.py diff OLD NEW           projects added, removed, or moved to a new revision
       manifest.py get FILE PATH TARGET   download PATH, at the revision of FILE, into TARGET

FILE is a manifest as `repo` uses it: default.xml of a branch, the output of
`repo manifest -r`, or the manifest_BUILD.xml that ci.android.com keeps for each build.
"""
import collections
import io
import os
import sys
import tarfile
import urllib.parse
import urllib.request
import xml.etree.ElementTree as ElementTree

# A remote may give a relative address: it starts from the address of the manifest itself.
MANIFEST_URL = 'https://android.googlesource.com/platform/manifest'

Project = collections.namedtuple('Project', 'path name revision fetch groups')


# [snippet:load]
def load(file):
    """Read a manifest. Return its default revision and a dictionary: path -> Project."""
    root = ElementTree.parse(file).getroot()
    remotes = {r.get('name'): r for r in root.findall('remote')}
    default = root.find('default')
    projects = {}
    for p in root.findall('project'):
        remote = remotes[p.get('remote') or default.get('remote')]
        path = p.get('path') or p.get('name')
        projects[path] = Project(
            path, p.get('name'),
            p.get('revision') or remote.get('revision') or default.get('revision'),
            urllib.parse.urljoin(MANIFEST_URL, remote.get('fetch')),
            (p.get('groups') or '').replace(',', ' ').split())
    return default.get('revision'), projects
# [/snippet]


# [snippet:locate]
def locate(projects, path):
    """Find the project that contains a path of the tree: the longest path that matches."""
    top = path.strip('/')
    while top and top not in projects:
        top = os.path.dirname(top)
    if not top:
        sys.exit(f'manifest.py: no project contains {path}')
    return projects[top], path.strip('/')[len(top):].strip('/')


def archive_url(project, inside):
    """Address of the archive that the gitiles server builds for one directory."""
    return (f'{project.fetch.rstrip("/")}/{project.name}/+archive/{project.revision}'
            + (f'/{inside}' if inside else '') + '.tar.gz')
# [/snippet]


def ranking(counter, limit):
    """Print the most frequent entries of a counter, then by name when equal."""
    for name, count in sorted(counter.items(), key=lambda item: (-item[1], item[0]))[:limit]:
        print(f'{count:6} {name}')


def summary(file):
    """Print what a manifest contains."""
    revision, projects = load(file)
    print(f'default revision   {revision}')
    print(f'projects           {len(projects)}')
    pinned = sum(len(p.revision) == 40 for p in projects.values())
    print(f'pinned to a commit {pinned}')
    print(f'not by default     {sum("notdefault" in p.groups for p in projects.values())}')
    print('top directories')
    ranking(collections.Counter(path.split('/')[0] for path in projects), 8)
    print('groups')
    ranking(collections.Counter(g for p in projects.values() for g in p.groups), 5)


def find(file, path):
    """Say which project owns a path."""
    project, inside = locate(load(file)[1], path)
    print(f'project  {project.name}\ncheckout {project.path}\nrevision {project.revision}')
    print(f'inside   {inside or "."}\narchive  {archive_url(project, inside)}')


def diff(old, new):
    """Compare two manifests, project by project."""
    a, b = load(old)[1], load(new)[1]
    for path in sorted(a.keys() | b.keys()):
        if path not in a:
            print(f'added    {path}')
        elif path not in b:
            print(f'removed  {path}')
        elif a[path].revision != b[path].revision:
            print(f'changed  {path} {a[path].revision[:12]} -> {b[path].revision[:12]}')


def get(file, path, target):
    """Download one directory at the revision of the manifest."""
    project, inside = locate(load(file)[1], path)
    with urllib.request.urlopen(archive_url(project, inside), timeout=60) as reply:
        data = reply.read()
    os.makedirs(target, exist_ok=True)
    with tarfile.open(fileobj=io.BytesIO(data)) as archive:
        # The filter refuses absolute paths and paths that leave the target directory.
        archive.extractall(target, filter='data')
    files = sum(len(names) for _, _, names in os.walk(target))
    print(f'{files} files of {project.name} at {project.revision[:12]}')


def main():
    """Call the function of the first argument."""
    commands = {('summary', 3): summary, ('find', 4): find, ('diff', 4): diff, ('get', 5): get}
    command = commands.get((sys.argv[1] if len(sys.argv) > 1 else '', len(sys.argv)))
    if not command:
        sys.exit(__doc__.strip())
    command(*sys.argv[2:])


if __name__ == '__main__':
    main()
