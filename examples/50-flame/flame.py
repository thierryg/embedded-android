#!/usr/bin/env python3
"""flame.py - draw a flame graph (SVG) from the samples of simpleperf.

Usage: simpleperf report-sample --show-callchain -i perf.data | flame.py [-w WIDTH] [TITLE] > flame.svg

Each rectangle is a function; it stands on its caller; its width is the share of the samples in which
it was on the stack. The horizontal order is alphabetical, not chronological.
"""
import argparse
import collections
import html
import re
import sys

ROW, MARGIN = 18, 30


def simple(symbol):
    """Shorten a C++ or Java symbol: no template arguments, parameters, tags, or return type."""
    symbol = re.sub(r'^\[linker\]|\[[^]]*\]', '', symbol).replace('std::__ndk1::', 'std::').replace('std::__1::', 'std::')
    previous = None
    while previous != symbol:                                   # innermost first
        previous, symbol = symbol, re.sub(r'<[^<>()]*>|\([^<>()]*\)', '', symbol)
    return symbol.strip().split(' ')[-1].replace(';', ':') or '?'


# [snippet:fold]
def fold(lines):
    """Count the identical stacks. Return {'main;update;checksum;': samples}."""
    stacks, frames, inside = collections.Counter(), [], False
    for line in lines:
        if line.startswith('sample:'):
            if frames:
                stacks[';'.join(reversed(frames)) + ';'] += 1
            frames, inside = [], True
        elif inside and line.lstrip().startswith('symbol: '):
            frames.append(simple(line.lstrip()[8:].rstrip()))   # from the innermost to main
    if frames:
        stacks[';'.join(reversed(frames)) + ';'] += 1
    return stacks


def rectangles(stacks):
    """Merge the common beginnings of the sorted stacks. Yield (depth, name, first sample, last)."""
    position, open_frames = 0, []                               # frames that are not finished
    for stack in sorted(stacks) + ['']:
        frames = stack.split(';')[:-1]
        common = 0
        while common < min(len(frames), len(open_frames)) and frames[common] == open_frames[common][0]:
            common += 1
        while len(open_frames) > common:
            name, start = open_frames.pop()
            yield len(open_frames), name, start, position
        open_frames += [(name, position) for name in frames[common:]]
        position += stacks.get(stack, 0)
# [/snippet]


def main():
    """Read the samples and write the picture."""
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument('-w', type=int, default=1000, metavar='WIDTH')
    parser.add_argument('title', nargs='?', default='Flame graph')
    options = parser.parse_args()
    title, page = options.title, options.w
    stacks = fold(sys.stdin)
    total = sum(stacks.values())
    if not total:
        sys.exit('flame: no sample')
    boxes = [box for box in rectangles(stacks) if (box[3] - box[2]) / total * page >= 1]
    height = (max(box[0] for box in boxes) + 1) * ROW + MARGIN
    print(f'<svg xmlns="http://www.w3.org/2000/svg" width="{page}" height="{height}" '
          f'font-family="monospace" font-size="11">')
    print(f'<text x="4" y="18" font-size="13">{html.escape(title)}, {total} samples</text>')
    for depth, name, start, end in boxes:
        x, width = start / total * page, (end - start) / total * page
        y = height - (depth + 1) * ROW
        color = ('#f4a261', '#f6bd60', '#f7a072', '#eec170')[len(name) % 4]
        label = name if len(name) * 6.7 < width - 4 else name[:max(0, int((width - 4) / 6.7) - 2)] + '..'
        label = label if width >= 34 else ''
        print(f'<g><title>{html.escape(name, quote=False)}: {end - start} samples, {100 * (end - start) / total:.1f}%</title>'
              f'<rect x="{x:.1f}" y="{y}" width="{width:.1f}" height="{ROW - 1}" fill="{color}"/>'
              f'<text x="{x + 3:.1f}" y="{y + 12}">{html.escape(label, quote=False)}</text></g>')
    print('</svg>')


if __name__ == '__main__':
    main()
