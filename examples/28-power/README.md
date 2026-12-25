# 28-power: wake locks, jobs, alarms, Doze

* `wakelock.cpp` keeps the system awake from a native program, first with the suspend service
  (`android.system.suspend.ISystemSuspend`, frozen interface copied in `hal/`), then with the file
  `/sys/power/wake_lock` of the kernel.
* `opalpower.apk` has no screen. The broadcast `SCHEDULE` makes it schedule a job (it waits until the
  device charges and nobody uses it) and three alarms for the same time: inexact, "while idle" and
  exact.

      make check

The test shows

1. the lock in `dumpsys suspend_control_internal --wakelocks`, and that it disappears with its
   process; a lock of the kernel would stay;
2. the constraints of the job, one by one, in `dumpsys jobscheduler`; `cmd jobscheduler run -s`
   refuses to run it, `run -f` ignores the constraints;
3. what `AlarmManagerService` plans for the three alarms, then the change when the device enters
   Doze: the first alarm moves to the next maintenance window, an hour later, the others do not.

      awake:                                  in Doze (IDLE):
      window flags=0x0 in +9m56s473ms         window flags=0x20 in +9m55s612ms
      window flags=0x20 in +9m56s473ms        exact flags=0x5 in +9m55s612ms
      exact flags=0x5 in +9m56s473ms          window flags=0x0 in +59m59s492ms

Doze is disabled in AOSP (`config_enableAutoPowerModes` is false): the test enables it with
`dumpsys deviceidle enable`, forces it for one second, and disables it again.
