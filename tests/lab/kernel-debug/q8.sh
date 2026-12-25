#!/bin/bash
# q8.sh - find how libvintf and its documentation treat optional HALs in compatibility matrices
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
grep -n "optional" system/libvintf/parse_xml.cpp system/libvintf/include/vintf/MatrixHal.h system/libvintf/CompatibilityMatrix.cpp system/libvintf/VintfObject.cpp | head -20
grep -n "optional=" hardware/interfaces/compatibility_matrices/*.xml
grep -il "optional" ../../doc/*vintf*; grep -n -i "optional" ../../doc/android_com_docs_core_architecture_vintf_fcm.txt | cut -c1-300 | head -12
grep -rn "requir" ../../doc/android_com_docs_core_architecture_vintf_fcm.txt | cut -c1-260 | head -14
