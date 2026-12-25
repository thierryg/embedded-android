#!/bin/bash
# q7.sh - print a VINTF compatibility matrix and count its required and optional HALs
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp/hardware/interfaces/compatibility_matrices
ls; sed -n 1,40p compatibility_matrix.202604.xml; grep -c "<hal" compatibility_matrix.202604.xml; grep -c "optional=\"true\"" *.xml
grep -n "optional" README* ../../../system/libvintf/*.md | head
cat Android.bp | tail -30
