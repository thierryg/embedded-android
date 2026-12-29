#!/bin/bash
# screen.sh - what a screen is for an application: density, size in dp, classes, resources.
#
# Usage: screen.sh WIDTHxHEIGHT DENSITY      the values that "wm size" and "wm density" print
#
# Same rules and same output as screen.py.
set -euo pipefail

# pixels to density-independent pixels, rounded to the nearest integer
dp() { echo $(((2 * 160 * $1 + density) / (2 * density))); }

# size_class VALUE "LIMIT..." NAME...: the name of the interval that contains the value
size_class() {
    local value=$1 limit
    for limit in $2; do
        [ "$value" -ge "$limit" ] || break
        shift
    done
    echo "$3"
}

if ! [[ $# = 2 && $1 =~ ^([1-9][0-9]*)x([1-9][0-9]*)$ && $2 =~ ^[1-9][0-9]*$ ]]; then
    echo 'usage: screen.sh WIDTHxHEIGHT DENSITY' >&2
    exit 1
fi
[[ $1 =~ ^([0-9]+)x([0-9]+)$ ]]
density=$2
width=$(dp "${BASH_REMATCH[1]}") height=$(dp "${BASH_REMATCH[2]}")
short=$((width < height ? width : height)) long=$((width < height ? height : width))

# The directory of a drawable that exists in all densities: scaling down is preferred.
for bucket in ldpi:120 mdpi:160 hdpi:240 xhdpi:320 xxhdpi:480 xxxhdpi:640; do
    name=${bucket%:*} dpi=${bucket#*:}
    [ "$dpi" -lt "$density" ] || break
done

if ((long < 470)); then old=small
elif ((long >= 960 && short >= 720)); then old=xlarge
elif ((long >= 640 && short >= 480)); then old=large
else old=normal; fi

printf 'scale      1 dp = %d.%03d pixels\n' $((density / 160)) $((density * 1000 / 160 % 1000))
echo "size       $width x $height dp, smallest width $short dp"
echo "drawables  $name ($dpi dpi)"
echo "class      $(size_class "$width" "600 840 1200 1600" compact medium expanded large extra-large) width," \
    "$(size_class "$height" "480 900" compact medium expanded) height"
echo "old name   $old"
