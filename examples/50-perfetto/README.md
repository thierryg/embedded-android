# 50-perfetto: record a trace and explain a slow start

* `src/`: the application `org.example.opal.trace`. Its start is slow for three reasons, each in a section
  of `android.os.Trace`: a calculation, a wait, and two hundred small requests to other processes.
* `start.pbtxt`: configuration of Perfetto (scheduler, Binder, sections of the framework, frames).
* `record.sh`: records while a command runs, and copies the trace to this machine.
* `get-tools.sh`: downloads `trace_processor_shell` (16 MB, checksum verified) into `$AA_WORK/tools/perfetto`.
* `startup.sql`: the questions. `startup.py` and `startup.sh` run them and print the answers.

      make
      ./get-tools.sh
      ./record.sh start.pbtxt start.pftrace am start -W -S -n org.example.opal.trace/.SlowActivity
      ./startup.py start.pftrace
      make check                          # 7 checks, about 20 seconds

The same file opens in the browser: <https://ui.perfetto.dev>, *Open trace file*. The page works
locally: the trace does not leave the computer unless you share it.
