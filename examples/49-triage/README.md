# 49-triage: what happened on this device?

`triage.py` and `triage.sh` read a bugreport (the zip or its text) or the output of `logcat -d -b all`, and
print one page: device, boot reason, memory, *period covered by each log buffer*, native crashes, Java
crashes, ANRs, errors of the framework (`wtf`), watchdog, and the reasons why processes were killed.
Equal causes are counted together.

      adb bugreport /tmp/report.zip && ./triage.py /tmp/report.zip
      adb logcat -d -b all | ./triage.py
      make check                                 # 9 checks, 5 seconds

`data/` contains the useful lines of a bugreport and of a log, recorded on the virtual device while the
authors of the examples worked with it. The crashes are those of `49-crash`.

The formats of the events are in `frameworks/base/services/core/java/com/android/server/am/EventLogTags.logtags`.
