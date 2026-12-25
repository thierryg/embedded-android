# 24-exit-info - why did the processes end?

The activity manager keeps the last ends of the processes of each package (API:
`ActivityManager.getHistoricalProcessExitReasons()`). These tools summarize them:

    adb shell dumpsys activity exit-info | ./exitinfo.py          # number of ends per reason
    adb shell dumpsys activity exit-info | ./exitinfo.sh -l       # one line per end

`sample.txt` is a shortened and edited output, for the test without device.
