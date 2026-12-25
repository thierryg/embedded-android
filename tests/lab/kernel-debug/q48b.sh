#!/bin/bash
# q48b.sh - extract the cause of each boot failure from the logs of removed HAL trials
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; O=$S/w/h/nohal; ls -la $O | awk '{print $5,$9}' | tr '\n' ';'; echo
for f in health power; do l=$(ls $O/*$f*.log | head -1); echo "== $f"; grep -a "Caused by" $l | sed 's/.*AndroidRuntime: //' | sort | uniq -c | sort -rn | head -3 | cut -c1-250; done
for f in graphics.composer gralloc vulkan audio; do l=$(ls $O/*$f*.log | head -1); echo "== $f"; grep -aE "Abort message|Cmdline:" $l | sed 's/.*F DEBUG *: //' | sort | uniq -c | sort -rn | head -5 | cut -c1-240; grep -aE "DEBUG *: +#0[0-7]" $l | sed 's/.*DEBUG *: *//' | head -6 | cut -c1-190; done
l=$(ls $O/*boot*.log | head -1); echo "== boot $l"; grep -aiE "boot_control|IBootControl" $l | sed 's/^[0-9-]* [0-9:.]* *[0-9]* *[0-9]* //' | sort | uniq -c | sort -rn | head -5 | cut -c1-220
grep -rn "class_start_all\|checkpoint" /dev/null
