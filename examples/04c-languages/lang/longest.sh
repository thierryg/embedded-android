#!/bin/sh
# longest.sh [LIMIT] - the same calculation in shell, for bash or for mksh, the shell of Android.
#
# It is not part of the application: copy it to /data/local/tmp and run it with "adb shell sh".
# The shell stores numbers as text or converts them at each step: it is the slowest of the family.

# longest LIMIT: print start * 1000 + steps for the longest chain that starts below LIMIT
longest() {
    best=0 most=0 start=1
    while [ $start -lt "$1" ]; do
        n=$start steps=0
        while [ $n -ne 1 ]; do
            if [ $((n % 2)) -eq 1 ]; then n=$((3 * n + 1)); else n=$((n / 2)); fi
            steps=$((steps + 1))
        done
        if [ $steps -gt $most ]; then best=$start most=$steps; fi
        start=$((start + 1))
    done
    echo $((best * 1000 + most))
}

longest "${1:-3000}"
