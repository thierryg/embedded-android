# 40-sandbox: what each sandbox refuses

The same probe (`jni/probe.cpp`, about twenty attempts: open a device, open a socket, trace
`init`, mount, execute a file that it has written...) runs in five places:

| Report     | How it is started                                     | User            |
|:-----------|:------------------------------------------------------|:----------------|
| `root`     | `su` of a userdebug build                             | 0               |
| `shell`    | `adb shell`                                           | 2000            |
| `runas`    | `run-as org.example.sandbox`                          | the application |
| `app`      | `MainActivity`, a process forked by the zygote        | the application |
| `isolated` | `IsolatedService`, declared `android:isolatedProcess` | 90000 to 99999  |

    make                  # bin/sandbox and bin/sandbox-app.apk
    make check            # 17 checks on the running device
    ./test.sh --table     # the five reports side by side

The application prints its reports in the log, tag `sandbox`. The probe runs each attempt in a
child process, because a system call refused by the seccomp filter kills its caller with `SIGSYS`.
It attaches to `init` with `PTRACE_SEIZE`, which does not stop it, and mounts only in a private
namespace: run as root, a careless probe would disturb the whole system.
