# 49-debugger: a breakpoint in Java and in C++

The same error (an average that forgets the first value) in an application and in a native program.

* `src/`, `AndroidManifest.xml`: the application `org.example.opal.meter`, debuggable.
* `meter.cpp`: the native program.
* `jdb.sh`: starts the application with `am start -D`, connects `jdb` to the JDWP thread of the process,
  stops in a method and prints fields.
* `lldb.sh`: starts the program under `lldb-server` and connects the `lldb` of the NDK.
* `relay.sh`: makes a port of the container of the virtual device visible on this machine. Not used when
  `AA_ADB=adb` selects the adb of this machine.

      make
      make check          # 8 checks, about 45 seconds; needs jdb (a JDK) and socat

`jdb` prints lines such as `Ignoring cmd ... from the VM`: the runtime sends messages of its own (DDM)
in the same connection.
