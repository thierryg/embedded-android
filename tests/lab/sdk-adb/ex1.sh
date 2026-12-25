#!/bin/bash
# ex1.sh - print the exit status of false with adb shell, shell -x and exec-out
for m in "shell false" "shell -x false" "exec-out false"; do bash $C adb $m </dev/null; echo "$m: $?"; done
