#!/bin/bash
# elfalign.sh - can these ELF files run on a kernel with 16 KB pages? Same output as elfalign.py.
#
# Usage: elfalign.sh FILE...
set -u

# number FILE OFFSET SIZE: read a little-endian number with od
number() { od -An -v -t "u$3" -j "$2" -N "$3" "$1" | tr -d ' '; }

bad=0
for path in "$@"; do
    min=
    if [ "$(od -An -v -t x1 -N 4 "$path" | tr -d ' ')" = 7f454c46 ]; then
        if [ "$(number "$path" 4 1)" = 2 ]; then # ELF64: positions of the fields
            offset=$(number "$path" 32 8) size=$(number "$path" 54 2) count=$(number "$path" 56 2)
            align=48 width=8
        else
            offset=$(number "$path" 28 4) size=$(number "$path" 42 2) count=$(number "$path" 44 2)
            align=28 width=4
        fi
        for ((i = 0; i < count; i++)); do
            entry=$((offset + i * size))
            [ "$(number "$path" $entry 4)" = 1 ] || continue # PT_LOAD
            value=$(number "$path" $((entry + align)) $width)
            [ -z "$min" ] || [ "$value" -lt "$min" ] && min=$value
        done
    fi
    if [ -z "$min" ]; then
        printf '%6s  %s: not a loadable ELF file\n' - "$path"
    elif [ "$min" -ge 16384 ]; then
        printf '%6d  %s: 16 KB pages: yes\n' "$min" "$path"
    else
        printf '%6d  %s: 16 KB pages: NO\n' "$min" "$path"
        bad=1
    fi
done
exit $bad
