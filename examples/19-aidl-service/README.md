# 19-aidl-service: a complete service with AIDL

`aidl/` defines the interface `org.example.opal.IMeter`: a parcelable, an enumeration, a
one-way callback, a file descriptor. The service `opal.meter` runs as a native daemon.

| File | What it shows |
|---|---|
| `meterd.cpp` | the server (NDK backend): threads, errors, death of a client, `dump()`, RPC Binder |
| `meter.cpp` | the native client: calls, a callback, a notification of death, a benchmark |
| `src/.../MeterClient.java` | the same client in Java, started with `app_process` |
| `checkapi.sh` | which changes of an interface are compatible, according to `aidl --checkapi` |
| `binder.mk` | the headers of the platform and the link library that the NDK does not contain |

    make                 # fetches 100 KB of headers of AOSP the first time
    make check           # on the virtual device of ../cuttlefish/cvd.sh, as root
    make generated       # the code that aidl generates in Java, C++ (two backends) and Rust

By hand, as root in Android:

    ./meterd &
    ./meter read 1; ./meter watch 5; ./meter bench; dumpsys opal.meter

`AServiceManager_addService()` is not an API for applications: it works here because the
processes started by `su` on a userdebug build run in a permissive SELinux domain. On a
product, the service needs a type, rules, and an entry in `service_contexts` (see chapter 19).

Expected result: `13 passed`.
