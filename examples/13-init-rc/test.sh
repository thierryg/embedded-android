#!/bin/bash
# test.sh - copy the init scripts of the device, and compare the Python and bash versions of
# the analyzer on several questions.
cd "$(dirname "$0")" && . ../lib.sh
need_device
root=$(mktemp -d "$AA_WORK/initrc.XXXXXX")
trap 'rm -r "$root"' EXIT
count=$(./pull.sh "$root/tree")
expect "scripts copied: $count" "^[1-9][0-9]+$" "$count"
while read -r question; do
    # shellcheck disable=SC2086  # the question is a list of words
    if cmp -s <(./initrc.py "$root/tree" $question) <(./initrc.sh "$root/tree" $question); then
        ok "$question: same answer in Python and bash"
    else
        ko "$question: different answers"
    fi
done <<'EOF'
trigger early-init
trigger post-fs-data
trigger boot
services
services main
sockets
waits
EOF
expect "zygote belongs to the class main" "^zygote +root +main " "$(./initrc.py "$root/tree" services main)"
expect "init gives its socket to logd" "^logdw +dgram\+passcred +0222" "$(./initrc.sh "$root/tree" sockets)"
expect "init waits for apexd" "wait_for_prop apexd.status activated" "$(./initrc.py "$root/tree" waits)"
finish
