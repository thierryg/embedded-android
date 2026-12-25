#!/bin/bash
# exp6.sh - third run of the SELinux experiment (chapter 41), without the limit of the audit messages
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
D=$LAB/w/g44
bash "$D/tool/exp4-sepolicy.sh" > "$D/exp6-sepolicy.log" 2>&1
exit 0
