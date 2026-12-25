#!/bin/bash
# test.sh - verify the reader of reports, the reader of archives, and one module of the CTS.
cd "$(dirname "$0")" && . ../lib.sh
url=https://dl.google.com/dl/android/cts/android-cts-17.2_r1-linux_x86-x86.zip

report="data/test_result.xml"
a=$(./report.py -w data/waivers.txt -d 2026-12-24 $report)
expect "three modules, one did not run" "^NOT RUN  OpalUpdateTest" "$a"
expect "an accepted failure is not a problem" "^waived .*IsForUsers" "$a"
expect "a waiver has an end" "^EXPIRED .*IsSignedWithOurKeys" "$a"
expect "the decision" "4 problems$" "$a"
expect "a report without any module is refused" "1 problems$" \
    "$(./report.py <(echo '<Result suite_name="CTS"/>'))"
expect "a report without any module, with bash" "1 problems$" \
    "$(./report.sh <(echo '<Result suite_name="CTS"/>'))"
for options in "" "-w data/waivers.txt" "-w data/waivers.txt -d 2026-11-01"; do
    expect "report.sh $options: same output" "^$" \
        "$(diff <(./report.py $options $report; echo $?) \
                <(./report.sh $options $report; echo $?))"
done

if curl -fsSI -m 10 "$url" >/dev/null 2>&1; then
    work=$(mktemp -d)
    trap 'rm -r "$work"' EXIT
    for program in py sh; do
        ./zipget.$program "$url" "$work/$program" 'CtsKernelConfigTestCases/' 'tools/README$' \
            >"$work/$program.txt"
    done
    expect "4 files of an archive of 30 GB" "^4 " "$(wc -l <"$work/py.txt") files"
    expect "zipget.sh: same files" "^$" \
        "$(diff -r "$work/py" "$work/sh"; diff "$work/py.txt" "$work/sh.txt")"
else
    echo "no network: zipget is not tested"
fi

need_device
if [ -d "$AA_WORK/cvd/cts/android-cts/testcases/CtsGestureTestCases" ]; then
    expect "a module of the CTS passes" "^FAILED +: 0" "$(./cts.sh run CtsGestureTestCases)"
    expect "the report is complete" "ready$" \
        "$(./report.sh "$AA_WORK/cvd/cts/android-cts/results/latest/test_result.xml")"
else
    echo "SKIP the CTS: ./cts.sh fetch && ./cts.sh get CtsGestureTestCases (470 MB)"
fi
finish
