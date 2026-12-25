#!/bin/bash
# pull.sh DIRECTORY - copy the init scripts of the device, with their absolute paths.
. "$(cd "$(dirname "$0")" && pwd)/../lib.sh"
[ $# = 1 ] || { echo "usage: pull.sh DIRECTORY" >&2; exit 1; }
mkdir -p "$1"
# /apex/NAME@VERSION is a second name of /apex/NAME: only the short one is copied.
adb exec-out "su root sh -c 'cd /; tar -chf - init.environ.rc \$(ls -d */etc/init 2>/dev/null) \
    \$(ls apex/*/etc/*rc | grep -v @) 2>/dev/null'" </dev/null | tar -xf - -C "$1"
find "$1" -name '*rc' | wc -l
