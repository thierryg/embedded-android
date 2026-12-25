#!/bin/bash
# exp4-vm.sh - launch the Microdroid virtual machine example of the repository
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w; bash $REPO/examples/43-vm/microdroid.sh
