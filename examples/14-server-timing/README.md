# 14-server-timing: where does system_server spend its time?

system_server logs the start and the end of each step of its boot (`SystemServerTiming`).
`server_timing.py` (and `server_timing.sh`, the same in bash and awk) rebuilds the nesting of the steps
for each thread and sorts them by their *own* time:

    adb reboot; adb wait-for-disconnect; adb wait-for-device
    adb logcat -G 16M                                   # a larger log, as early as possible: a restart resets it
    adb logcat -d -v monotonic,uid > boot.txt           # when the home screen is there
    ./server_timing.py boot.txt 20

`sample.txt` comes from a real boot of the virtual device; the beginning had already been overwritten in the
log, hence some `?`. Expected: `14-server-timing: 5 passed, 0 failed`.
