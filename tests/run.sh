#!/bin/bash
# run.sh - run the tests of the examples, keep one log for each, and print a summary.
#
# Usage: tests/run.sh [-j N] [--slow | --only-slow] [--list] [NAME...]
#
#   NAME      a directory of examples/, complete or its beginning: "44" runs 44-ota and 44-payload
#   -j N      run N tests at the same time (default 1; 3 is reasonable, but measured times change);
#             those that fail run again at the end, alone
#   --slow    also run the scripts that "make check" leaves out: they start and restart the
#             second virtual device (3 GB of memory, several minutes each), and wait for each other
#   --only-slow   run these scripts only
#   --list    print what would run, and stop
#
# The logs go to $AA_WORK/test-logs. The exit status is 0 when nothing failed.
root=$(cd "$(dirname "$0")/.." && pwd)
. "$root/examples/env.sh"
export logs=$AA_WORK/test-logs

# one NAME COMMAND...: run one test, print one line
one() {
    local name=$1 log=$logs/$1.log start=$SECONDS status result=ok problems=
    shift
    "$@" >"$log" 2>&1 </dev/null
    status=$?
    if [ $status != 0 ]; then
        result=FAILED
    elif grep -q SKIP "$log" && ! grep -q '^ok ' "$log"; then
        result=skipped
    fi
    # one printf for everything: the lines of parallel tests do not mix
    [ $result != FAILED ] || problems=$'\n'$(grep -m3 '^FAIL' "$log" | cut -c1-150 | sed 's/^/         /')
    printf '%-8s %-28s %4d s  %s%s\n' "$result" "$name" $((SECONDS - start)) \
        "$(grep -E '[0-9]+ passed, [0-9]+ failed' "$log" | tail -1 | sed 's/^[^:]*: //')" "$problems"
}
export -f one

slow='' only='' list='' jobs=1 names=()
while [ $# -gt 0 ]; do
    case $1 in
    --slow) slow=1 ;;
    --only-slow) slow=1 only=1 ;;
    --list) list=1 ;;
    -j) jobs=$2; shift ;;
    -*) sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
    *) names+=("$1") ;;
    esac
    shift
done

# selected: print one line for each test: its name, then its command
selected() {
    local directory script name wanted
    for directory in "$root"/examples/[0-9][0-9]*/; do
        name=$(basename "$directory")
        for wanted in "${names[@]-}"; do
            [[ $name == "$wanted"* ]] || continue
            [ -n "$only" ] || echo "$name make -s -C $directory check"
            for script in ${slow:+"$directory"*.sh}; do
                # a long test: its name says so, or it ends with the function that counts the results
                case $(basename "$script") in
                test.sh) continue ;;
                test-*.sh | check-*.sh) ;;
                *) grep -q 'lib\.sh' "$script" && grep -qE '^finish$' "$script" || continue ;;
                esac
                [ ! -x "$script" ] || echo "$name-$(basename "$script" .sh) $script"
            done
            break
        done
    done
}

# lane first|second: keep the tests of one device. Those of the second device wait for each other: they
# get one place of their own, otherwise they would block all the others.
lane() {
    local name command script device
    while read -r name command; do
        script=${command##* }
        [[ $command != make* ]] || script=$(sed 's/.* -C //; s/ check$//' <<<"$command")/test.sh
        device=first
        ! grep -qE 'cvd(2|\$CVD_NUM)\.lock' "$script" 2>/dev/null || device=second
        [ $device != "$1" ] || echo "$name $command"
    done
}

[ -z "$list" ] || { selected | cut -d' ' -f1; exit 0; }
mkdir -p "$logs"
summary=$logs/summary${only:+-slow}
if [ "$jobs" = 1 ]; then
    selected | xargs -L 1 bash -c 'one "$@"' one | tee "$summary"
else
    {
        selected | lane second | xargs -r -L 1 bash -c 'one "$@"' one &
        selected | lane first | xargs -r -P $((jobs - 1)) -L 1 bash -c 'one "$@"' one
        wait
    } | tee "$summary"
fi
# Two tests at the same time can disturb each other: they share one screen and one package manager.
# A failure only counts if the test also fails alone.
again=$(awk '$1 == "FAILED" { print $2 }' "$summary")
if [ "$jobs" -gt 1 ] && [ -n "$again" ]; then
    echo "--- again, one at a time"
    grep -v '^FAILED\|^  ' "$summary" > "$summary.new"; mv "$summary.new" "$summary"
    selected | grep -E "^($(paste -sd'|' <<<"$again")) " | xargs -L 1 bash -c 'one "$@"' one | tee -a "$summary"
fi
echo "$(grep -c '^ok ' "$summary") passed, $(grep -c '^FAILED' "$summary") failed," \
    "$(grep -c '^skipped' "$summary") skipped; logs in $logs"
! grep -q '^FAILED' "$summary"
