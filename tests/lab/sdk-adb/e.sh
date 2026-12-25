#!/bin/bash
# e.sh - print the source of the ndkstubgen generator of AOSP
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
cat build/soong/cc/ndkstubgen/__init__.py | sed -n 17,700p
