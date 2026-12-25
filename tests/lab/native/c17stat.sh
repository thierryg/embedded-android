#!/bin/bash
# c17stat.sh - count running daemons by class, user and partition of origin from a saved list
D=$1; f=$D/C/daemons.txt
echo "running: $(tail -n +2 $f | wc -l)"
echo "by class:"; tail -n +2 $f | awk '{print $5}' | sort | uniq -c | sort -rn
echo "by user:"; tail -n +2 $f | awk '{print $3}' | sort | uniq -c | sort -rn | head -14
echo "by origin:"; tail -n +2 $f | awk '{print $7}' | sed -E 's#^/(apex/com.android.hardware|apex/com.google.cf)[^/]*/.*#vendor-apex#; s#^/(system|vendor|product|system_ext|apex|odm)/.*#\1#' | sort | uniq -c | sort -rn
echo; tail -n +2 $f | awk '{print $1, $7}' | grep apex | sed -E 's#/etc.*##' | head -70
