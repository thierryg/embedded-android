#!/bin/bash
# kc.sh - list the configuration options that exist only in the Android tree.
# Used by: ch. 45b.
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/h
for f in $(cd ackdiff/files; find . -name "Kconfig*" | sort); do
  u=up618/linux-6.18.32/$f; [ -f $u ] || u=/dev/null
  diff -U0 $u ackdiff/files/$f | grep -E "^\+config|^\+menuconfig|^-config" | sed "s|^|$f |"
done
