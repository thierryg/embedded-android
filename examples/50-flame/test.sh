#!/bin/bash
# test.sh - profile a program whose work is known, and draw it.
cd "$(dirname "$0")" && . ../lib.sh
need_device
push bin/hot
# The software clock works on every device; "cpu-cycles" needs the counters of the processor.
sh_user "cd $T; simpleperf record -e cpu-clock:u -f 1000 --call-graph fp -o hot.data ./hot 2 2>&1" | grep Samples
sh_user "simpleperf report-sample --show-callchain -i $T/hot.data 2>/dev/null" > bin/samples.txt
sh_user "rm $T/hot $T/hot.data"

./flame.py "hot" < bin/samples.txt > bin/flame.svg
sed -n 's/.*<title>\(.*\)<\/title>.*/\1/p' bin/flame.svg | grep -E "^(main|read_values|sort_values|checksum|parse_line)" | sort -t: -k2 -rn
expect "the program starts in __libc_init" "<title>__libc_init: [0-9]+ samples, (9[0-9]|100)" "$(cat bin/flame.svg)"
for function in read_values sort_values checksum parse_line; do
    expect "$function is in the picture" "<title>$function: [0-9]+ samples" "$(cat bin/flame.svg)"
done
expect "same picture with bash" "^$" "$(./flame.sh "hot" < bin/samples.txt | diff - bin/flame.svg)"
finish
