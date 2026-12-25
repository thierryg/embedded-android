# 15-bootchart: where does the time of the boot go?

When the file `/data/bootchart/enabled` exists, init copies `/proc/stat`, `/proc/diskstats`, and the
`/proc/PID/stat` of all processes every 200 ms during the boot. `bootchart.py` (and `bootchart.sh`, the
same in bash and awk) summarizes these files:

    ./capture.sh /tmp/chart                  # enables the chart, RESTARTS the device, copies the files
    ./bootchart.py /tmp/chart load 0.5       # CPU and disk use, every half second
    ./bootchart.py /tmp/chart top 20         # the processes that used the most CPU time

`sample/` contains a real boot of the virtual device (one process sample out of 12, to keep it
small). `make check` compares both versions on it. Expected: `15-bootchart: 5 passed, 0 failed`.
