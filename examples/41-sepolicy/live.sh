#!/bin/bash
# live.sh - on the second virtual device: a daemon that is refused, the denials, and the rules.
#
# Usage: live.sh        about 1 minute (not a part of "make check": it loads other policies)
#
# The kernel accepts a new policy at any time from a domain that may load it: here the root shell
# of a userdebug build. A restart gives back the policy of the build.
set -uo pipefail
cd "$(dirname "$0")" || exit 1
export CVD_NUM=2 CVD_MEM=${CVD_MEM:-3072} CVD_CPUS=${CVD_CPUS:-3}
. ../lib.sh
exec 9>"$AA_WORK/cvd2.lock"; flock 9        # one user of the second device at a time
cvd=../cuttlefish/cvd.sh
opald=aosp/device/example/opal/sepolicy/private/opald.te
tmp=$AA_WORK/sepolicy/live; mkdir -p "$tmp"
export EXTRA_CIL=$AA_WORK/sepolicy/build/extra.cil           # denials.sh must know the domain opald
trap '$cvd stop; $cvd start --noresume; $cvd stop' EXIT

# on COMMAND: run it as root on the second device
on() { $cvd sh "$1" 2>&1 | tr -d '\r'; }
# load NAME FILE.te...: compile the policy with these files, and load it
load() {
    local name=$1; shift
    ./compile.sh -n "$@" | tail -1
    push "$AA_WORK/sepolicy/build/policy" "aa-$name"
    on "load_policy $T/aa-$name && echo 'policy $name loaded'; rm $T/aa-$name"
}
# [snippet:daemon]
# daemon: what opald does: write its state, read it again, and try a file that is not its own.
# "| cat": opald may not use the socket of adbd, and would be silent.
daemon() {
    on 'logcat -b all -c; cd /; runcon u:r:opald:s0 sh -c "
            id -Z; echo started > /data/misc/opal/state; cat /data/misc/opal/state
            cat /data/system/packages.list | head -1" < /dev/null 2>&1 | cat; sleep 1'
}
# [/snippet]
$cvd start --noresume || exit 1
# [snippet:rate]
# The kernel keeps 5 audit records per second, and one refusal makes up to 4 of them: remove the limit.
on 'setprop persist.logd.audit.rate 0; sleep 2'
# [/snippet]

sed '/opal_data_file:/d' $opald > "$tmp/forgotten.te"           # the rules of /data/misc/opal are missing
load forgotten "$tmp/forgotten.te" demo.te
# [snippet:label]
on 'mkdir /data/misc/opal && chcon u:object_r:opal_data_file:s0 /data/misc/opal; ls -dZ /data/misc/opal'
# [/snippet]
echo "== enforced"; answer=$(daemon); echo "$answer"
expect "the domain is right" "^u:r:opald:s0" "$answer"
expect "the daemon cannot write its state" "opal/state: Permission denied" "$answer"
answer=$(./denials.sh); echo "$answer"
expect "one denial at a time: the first check failed" "allow opald opal_data_file:dir search;" "$answer"

echo "== permissive domain"
{ cat "$tmp/forgotten.te"; echo "permissive opald;"; } > "$tmp/permissive.te"
load permissive "$tmp/permissive.te" demo.te
answer=$(daemon); echo "$answer"
expect "the daemon works" "^started" "$answer"
answer=$(./denials.sh); echo "$answer"
expect "all the denials are visible" "allow opald opal_data_file:file .*create" "$answer"
expect "and one of them must never be allowed" "FORBIDDEN by" "$answer"
on 'rm /data/misc/opal/state'

echo "== the rules of opald.te"
load complete $opald demo.te
answer=$(daemon); echo "$answer"
expect "the daemon writes its state" "^started" "$answer"
expect "and only its own files" "packages.list: Permission denied" "$answer"
./denials.sh
on 'getenforce; ls -Z /data/misc/opal'
finish
