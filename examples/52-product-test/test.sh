#!/bin/bash
# test.sh - run the acceptance tests alone, then inside the harness of the CTS if it is there.
cd "$(dirname "$0")" && . ../lib.sh

need_device
push bin/OpalProductTest
a=$(sh_user "$T/OpalProductTest; rm $T/OpalProductTest")
grep -E '^\[  (FAILED|PASSED|SKIPPED)' <<<"$a"
expect "SELinux, /data, and three services are good" "\[  PASSED  \] 5 tests" "$a"
expect "a userdebug build is refused" "FAILED  \] OpalBuild.IsForUsers" "$a"
expect "a service that does not exist is found" "IOpal/default is missing" "$a"
expect "a test without object is skipped" "SKIPPED \] OpalSecurity.AdbNeedsAnAuthorization" "$a"

if [ -f "$AA_WORK/cvd/cts/android-cts/tools/tradefed.jar" ]; then
    a=$(./night.sh -k -w /dev/null)
    expect "without waivers the nightly job refuses it, and saves the logs" "logs in " "$a"
    out=$(sed -n 's/^logs in //p' <<<"$a")
    expect "the logs are there" "^4$" \
        "$(cd "$out" && find summary.txt logcat.txt kernel.txt dropbox.txt -size +0 | wc -l)"
    a=$(../52-cts/report.sh -w data/waivers.txt "$out/test_result.xml")      # the same run
    echo "$a"
    expect "it is accepted with three waivers" "3 waived, 1 skipped; ready" "$a"
else
    echo "SKIP the harness: ../52-cts/cts.sh fetch (470 MB)"
fi
finish
