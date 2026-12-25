#!/bin/bash
# show.sh - print the class files that kotlinc generates from src/org/example/kt/Constructs.kt.
#
# Usage: show.sh [CLASS [METHOD]]     default: the members of every class
#        show.sh ConstructsKt callers      the bytecode of one method
#        show.sh SuspendKt measure         the state machine of a suspend function
# It reads the classes that "make" left in $AA_WORK/build/04e-kotlin.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$AA_WORK/build/04e-kotlin/classes/org/example/kt"
run() { "$here/../container.sh" "$@"; }
case $# in
0)  run javap -p ConstructsKt.class Point.class Quit.class Radio.class 'Radio$Companion.class' Millis.class ;;
1)  run javap -p "$1.class" ;;
*)  run javap -p -c "$1.class" | awk -v m=" $2(" 'index($0, m) {p = 1} p {print} /^$/ {p = 0}' ;;
esac
