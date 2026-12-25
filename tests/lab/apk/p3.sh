#!/bin/bash
# p3.sh - check the shared library fallback to a copy inside the application, and try restorecon
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/04b-shared-library; . ../lib.sh; . ./report.sh; need_device
out=$(grep '^package:' $AA_WORK/../K/sys1.log)
expect "deleted (recorded output)" "^package:$APP.fallback package:$APP.jar $" "$(sort <<<"$out" | tr '\n' ' ')"
install fallback
report fallback direct
expect "the one that contains a copy uses it" "runs version 1" "$out"
expect "from its own file" "same loader as the application" "$out"
sh_user "echo x > $T/k.tmp; restorecon $T/k.tmp 2>/dev/null && rm $T/k.tmp && echo restorecon-ok; pm uninstall $APP.fallback; pm list packages $APP"
finish
