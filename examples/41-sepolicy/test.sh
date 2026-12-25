#!/bin/bash
# test.sh - questions to the policy of the device (Python, bash, and the kernel must agree), then
# the compilation of a new domain. Nothing is loaded in the device: see live.sh for that.
cd "$(dirname "$0")" && . ../lib.sh
need_device
[ -f "$AA_WORK/sepolicy/order" ] || ./fetch.sh >/dev/null
opald=aosp/device/example/opal/sepolicy/private/opald.te

# both QUESTION: ask the two programs; $answer is the answer if it is the same
both() {
    answer=$(python3 who.py "$@" 2>&1)
    [ "$answer" = "$(./who.sh "$@" 2>&1)" ] && ok "who.py = who.sh: $*" || ko "who.py and who.sh differ: $*"
}
both who vold_data_file dir write
expect "only vold and its helper write its directory" "^2 lines$" "$answer"
both can bootanim
both never untrusted_app proc file read
expect "an application must never read /proc files without a label" "app_neverallows.te" "$answer"
both type untrusted_app
expect "a domain has its attributes" "appdomain" "$answer"
both who no_such_type file read
expect "an unknown type is an error" "neither a type nor an attribute" "$answer"

# The kernel evaluates the loaded policy: the same number of domains?
for question in "vold_data_file dir write" "sysfs_wake_lock file write"; do
    policy=$(python3 who.py who $question | awk '!/lines$/ && NF { print $1 }' | sort -u | wc -l)
    kernel=$(./ask-kernel.sh $question 2>/dev/null | wc -l)
    [ "$policy" = "$kernel" ] && ok "the kernel gives the same $kernel domains for $question" ||
        ko "$question: $policy in the files, $kernel in the kernel"
done

report=$(./denials.sh denials.txt)
expect "denials of the same kind are one rule" "allow opald opal_data_file:file [{] create write open [}];" "$report"
expect "a permissive domain is marked" "permissive opald" "$report"

if command -v m4 >/dev/null; then
    expect "the new domain compiles with the policy of the device" "5 types" "$(./compile.sh -n $opald 2>&1)"
    # opald is not in the device: EXTRA_CIL gives its attributes to the two programs.
    EXTRA_CIL=$AA_WORK/sepolicy/build/extra.cil both never opald opald capability dac_override
    expect "a domain that is not in the device, with EXTRA_CIL" "domain.te" "$answer"
    # The full check, once: three rules are refused, those of bad.te. So opald.te breaks nothing.
    refused=$(./compile.sh $opald bad.te 2>&1) && ko "bad.te was accepted" || ok "opald.te with bad.te is refused"
    expect "because of three rules" "^3$" "$(grep -c '^(allow' <<<"$refused")"
    expect "all of bad.te" "^3$" "$(grep -cE '^.allow (untrusted_app opal_data_file|opald (self|system_data_file)) ' <<<"$refused")"
else
    echo "     no m4 on this machine: the compilation is skipped"
fi
finish
