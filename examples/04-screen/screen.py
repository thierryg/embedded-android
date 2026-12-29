#!/usr/bin/env python3
"""screen.py - what a screen is for an application: density, size in dp, classes, resources.

Usage: screen.py WIDTHxHEIGHT DENSITY      the values that "wm size" and "wm density" print

The rules are those of Android 17: DisplayContent (rounding), Configuration.reduceScreenLayout
(the old sizes), ResTable_config::isBetterThan (choice of a drawable), and the breakpoints of
the window size classes, for an application that fills the screen.
"""
import re
import sys

BUCKETS = [('ldpi', 120), ('mdpi', 160), ('hdpi', 240), ('xhdpi', 320), ('xxhdpi', 480), ('xxxhdpi', 640)]


def dp(pixels, density):
    """Convert pixels to density-independent pixels, rounded to the nearest integer."""
    return (2 * 160 * pixels + density) // (2 * density)


# [snippet:bucket]
def best_bucket(density):
    """Choose the directory of a drawable that exists in all densities: scaling down is preferred."""
    return next((bucket for bucket in BUCKETS if bucket[1] >= density), BUCKETS[-1])
# [/snippet]


def size_class(value, limits, names):
    """Give the name of the interval that contains the value."""
    return names[sum(value >= limit for limit in limits)]


def old_size(long_side, short_side):
    """Give the size of the qualifiers small, normal, large, xlarge (before Android 3.2)."""
    if long_side < 470:
        return 'small'
    if long_side >= 960 and short_side >= 720:
        return 'xlarge'
    return 'large' if long_side >= 640 and short_side >= 480 else 'normal'


def main():
    """Print the description of one screen."""
    match = re.fullmatch(r'([1-9]\d*)x([1-9]\d*)', sys.argv[1]) if len(sys.argv) == 3 else None
    if not match or not re.fullmatch(r'[1-9]\d*', sys.argv[2]):
        sys.exit('usage: screen.py WIDTHxHEIGHT DENSITY')
    density = int(sys.argv[2])
    width, height = (dp(int(value), density) for value in match.groups())
    name, value = best_bucket(density)
    wide = size_class(width, (600, 840, 1200, 1600), ('compact', 'medium', 'expanded', 'large', 'extra-large'))
    high = size_class(height, (480, 900), ('compact', 'medium', 'expanded'))
    print(f'scale      1 dp = {density * 1000 // 160 / 1000:.3f} pixels')
    print(f'size       {width} x {height} dp, smallest width {min(width, height)} dp')
    print(f'drawables  {name} ({value} dpi)')
    print(f'class      {wide} width, {high} height')
    print(f'old name   {old_size(max(width, height), min(width, height))}')


if __name__ == '__main__':
    main()
