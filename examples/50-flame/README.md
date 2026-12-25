# 50-flame: where does the processor time go?

* `hot.cpp`: a program that spends its time in known functions.
* `flame.py`, `flame.sh`: read the samples of `simpleperf` and draw a flame graph in SVG, with a tooltip
  for each function.

      make
      adb push bin/hot /data/local/tmp
      adb shell 'cd /data/local/tmp; simpleperf record -e cpu-clock:u -f 1000 --call-graph fp -o hot.data ./hot 3'
      adb shell simpleperf report-sample --show-callchain -i /data/local/tmp/hot.data | ./flame.py hot > flame.svg
      make check                       # 6 checks, about 10 seconds

For an application (`debuggable` or `profileable`): `simpleperf record --app PACKAGE ...`. On a real device,
omit `-e cpu-clock:u`: the default is the cycle counter of the processor, which the virtual device does not have.

The NDK contains the complete tools: `simpleperf/app_profiler.py`, `report_html.py`, `stackcollapse.py`.
The figure of the book was made with this example and `flame.py -w 640`, then `cairosvg flame.svg -s 3 -o flame.png`.
