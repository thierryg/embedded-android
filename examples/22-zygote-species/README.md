# 22-zygote-species - one service, four zygotes

The application has the same small bound service four times: in Java and in C++, with and
without a zygote of its own. The service answers one transaction with its process number,
its parent, its user, its memory and the process that ran the preload code.

| Service | Attributes in the manifest | Parent |
|---|---|---|
| `Managed` | `isolatedProcess` | `zygote64` |
| `ManagedPreloaded` | `isolatedProcess`, `useAppZygote` | the zygote of the application |
| `Native` | `isolatedProcess`, `nativeService` | `zygote_next` |
| `NativePreloaded` | `isolatedProcess`, `nativeService`, `useAppZygote` | the native zygote of the application |

`Report.java` is an instrumentation: `am instrument -w org.example.species/.Report` prints the
table. `jni/native_service.h` declares the functions of the API level 37 that the NDK of the
examples does not have yet.

The first native service of the device starts `zygote_next`, which then keeps running until
the next boot. Do not stop it by hand: system_server keeps its connection, and the following
native services fail. On the tested version the native zygote of the
application also survives the uninstallation; the test kills it. Everything else is removed by
`make check`.
