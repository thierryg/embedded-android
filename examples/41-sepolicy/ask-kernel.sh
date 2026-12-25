#!/bin/bash
# ask-kernel.sh - the same question as "who.sh who", answered by the kernel of the device.
#
# Usage: ask-kernel.sh TARGET CLASS PERMISSION      prints the domains that have the right
#
# The kernel evaluates one pair of contexts at a time, constraints included, exactly as for a
# real access. The list of the domains comes from who.sh. Needs root (a userdebug build).
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib.sh"
need_device
[ $# = 3 ] || { sed -n '2,/^set/s/^# \{0,1\}//p' "$0" >&2; exit 1; }
"$here/who.sh" type domain | grep -v " lines$" > "$AA_WORK/sepolicy/domains"
role=object_r; ! grep -qx "$1" "$AA_WORK/sepolicy/domains" || role=r      # a process as target
push "$AA_WORK/sepolicy/domains" aa-domains
# [snippet:access]
sh_root "
fs=/sys/fs/selinux
index=\$(cat \$fs/class/$2/index) && bit=\$(cat \$fs/class/$2/perms/$3) || exit 1
while read -r domain; do
    exec 3<>\$fs/access                               # one question and one answer for each open()
    echo u:r:\$domain:s0 u:$role:$1:s0 \$index >&3
    read -r allowed other <&3                         # a mask, in hexadecimal
    [ \$((0x\$allowed >> (bit - 1) & 1)) = 0 ] || echo \$domain
done < $T/aa-domains; rm $T/aa-domains" | sort
# [/snippet]
