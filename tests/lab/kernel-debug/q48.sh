#!/bin/bash
# q48.sh - list VINTF treble tests and summarize crashes in boot logs with a HAL removed
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; cd $S/w/aosp/test/vts-testcase/hal/treble/vintf; ls | tr '\n' ' '; echo
grep -hoE "^TEST_P?F?\(.*|^TEST_P\(.*" *.cpp | cut -c1-110
for f in health graphics.composer gralloc vulkan audio power; do l=$(ls $S/w/h/nohal/*$f*.log | head -1); echo "=== $(basename $l) $(grep -ac . $l)"; grep -aE "FATAL EXCEPTION IN SYSTEM" -A4 $l | sed 's/^[0-9-]* [0-9:.]* *[0-9]* *[0-9]* //' | grep -vE "FATAL|PID" | sort | uniq -c | sort -rn | head -3 | cut -c1-230; grep -aE " F (libc|DEBUG) *: (Abort message|.*Fatal signal)| F [A-Za-z]+ *: |Abort message" $l | sed 's/^[0-9-]* [0-9:.]* *[0-9]* *[0-9]* //' | sed 's/0x[0-9a-f]*//g; s/pid [0-9]*//g; s/tid [0-9]*//g' | sort | uniq -c | sort -rn | head -4 | cut -c1-230; done
