#!/usr/bin/env python3
"""stats.py - median, dispersion and confidence interval of measurements, and a comparison.

Usage: stats.py [FILE]           FILE: one measurement per line, "ROUND NAME VALUE"

The interval contains the true median with a probability of 95%, whatever the distribution: its
limits are two of the measurements, chosen with the binomial law. The first name is the
reference: the others are compared with it round by round, because two measurements of one round
had the same conditions.
"""
import math
import sys


# [snippet:interval]
def interval(values):
    """Return the 95% interval of the median of a sorted list, or None if it is too short."""
    n, rank, tail = len(values), 0, 0.0
    while True:                                  # how many values may be ignored at each end?
        tail += math.comb(n, rank) / 2 ** n      # probability that <= rank values are below it
        if tail > 0.025:
            break
        rank += 1
    return (values[rank - 1], values[n - rank]) if rank else None


def quantile(values, q):
    """Quantile of a sorted list, with a linear interpolation."""
    position = (len(values) - 1) * q
    low = int(position)
    high = min(low + 1, len(values) - 1)
    return values[low] + (values[high] - values[low]) * (position - low)
# [/snippet]


def between(limits):
    """Return the text that describes an interval."""
    return f'95% interval {limits[0]:+.0f} to {limits[1]:+.0f}'


def main():
    """Read the measurements, print one line per name, then compare with the first one."""
    if len(sys.argv) > 2 or sys.argv[1:2] == ['-h']:
        sys.exit(__doc__)
    groups = {}
    with open(sys.argv[1]) if len(sys.argv) == 2 else sys.stdin as source:
        for line in source:
            fields = line.split()
            if len(fields) == 3:
                groups.setdefault(fields[1], {})[fields[0]] = float(fields[2])
    print(f'{"":12}   n     min  median   mean     max     IQR   95% interval of the median')
    for name, rounds in groups.items():
        values = sorted(rounds.values())
        median, spread = quantile(values, 0.5), quantile(values, 0.75) - quantile(values, 0.25)
        limits = interval(values)
        text = f'{limits[0]:.0f} to {limits[1]:.0f}' if limits else 'needs 6 values'
        mean = sum(values) / len(values)
        print(f'{name:12} {len(values):3} {values[0]:7.0f} {median:7.0f} {mean:6.0f} '
              f'{values[-1]:7.0f} {spread:7.0f}   {text}')
    reference, *others = groups
    for name in others:
        first = groups[reference]
        pairs = sorted(value - first[number] for number, value in groups[name].items()
                       if number in first)
        limits = interval(pairs)
        text = f'{name} - {reference}: {quantile(pairs, 0.5):+.0f} in {len(pairs)} rounds'
        if not limits:
            print(f'{text}, needs 6 rounds')
        elif limits[0] <= 0 <= limits[1]:
            print(f'{text}, {between(limits)}: no conclusion')
        else:
            print(f'{text}, {between(limits)}: a real difference')


if __name__ == '__main__':
    main()
