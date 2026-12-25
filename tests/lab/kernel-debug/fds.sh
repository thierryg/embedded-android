#!/bin/bash
# fds.sh - who has files open on the mount of the project (read only)
M=$HOME/Downloads/CV
for p in /proc/[0-9]*; do
    n=$(ls -l $p/fd 2>/dev/null | grep -c -- "-> $M/")
    m=$(grep -c "$M/" $p/maps 2>/dev/null)
    [ "$n" -gt 0 ] || [ "${m:-0}" -gt 0 ] && echo "$n $m ${p#/proc/} $(tr '\0' ' ' < $p/cmdline 2>/dev/null | cut -c1-110)"
done | sort -rn | head -15
