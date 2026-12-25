#!/bin/bash
# exp4-apex.sh - launch the APEX module cycle example of the repository
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export AA_WORK=$LAB/w; bash $REPO/examples/44b-apex/module-cycle.sh
