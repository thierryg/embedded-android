---
title: Binder and AIDL
subtitle: service, dumpsys, lshal, aidl, VINTF
version: Android 17, December 2026
number: 10
size: 8.2
---

## Which services

| Command | Meaning |
|---|---|
| `service list` | names and interfaces |
| `service check NAME` | is it registered |
| `dumpsys -l`, `dumpsys NAME [ARGS]` | names; state |
| `dumpsys --pid NAME` | process that offers it |
| `dumpsys --clients NAME` | processes that hold it |
| `dumpsys --thread NAME` | Binder threads in use |
| `dumpsys --stability NAME` | `vintf`, `system`... |
| `cmd NAME help` | commands, if there are some |
| `lshal` | HIDL services only |

## Call by hand

| Command | Meaning |
|---|---|
| `service call NAME CODE [ARGS]` | CODE: 1 for the first method of the interface |
| `i32 5`, `i64 5`, `f 1.5`, `d 1.5` | numbers; also `u32`, `u64` |
| `s16 text`, `null` | UTF-16 string; null object |
| `fd FILE` | an open file |

`service call activity 1598968902` asks for the name of the interface (`INTERFACE_TRANSACTION`). The codes change between versions: for tests only.

## AIDL

```
package org.example.opal;
@VintfStability
interface IOpal {
    const int MAX_LEVEL = 255;
    int getLevel(in int channel);
    void setLevel(in int channel, in int level);
    oneway void register(in IOpalCallback callback);
}
```

| Element | Meaning |
|---|---|
| `int long boolean byte char float double` | also `String`, `T[]`, `List<T>`, `T[4]` |
| `in`, `out`, `inout` | who fills the parameter |
| `oneway` | returns at once; no result, no error |
| `@nullable` | the value may be null |
| `parcelable P { int a = 0; }` | structure; fields have default values |
| `union`, `@Backing(type="int") enum` | one of several; enumeration |
| `ParcelFileDescriptor`, `IBinder` | descriptor; object |
| `ParcelableHolder` | room for a vendor extension |
| `@UnsupportedAppUsage`, `@EnforcePermission("X")` | Java only: hidden use; permission check |

| Tool | Meaning |
|---|---|
| `aidl --lang=ndk -o O -h H F.aidl` | `java`, `cpp`, `rust`; `--structured` |
| `m NAME-update-api`, `m NAME-freeze-api` | record the API; freeze a version |
| `aidl --checkapi=compatible OLD NEW` | is it a compatible change |

Compatible: a method at the end, a field with a default value at the end, a constant. Not compatible: anything in the middle, another type.

## Server and client

```
// NDK C++
struct Opal : BnOpal {
  ndk::ScopedAStatus getLevel(int32_t c, int32_t* r) override;
};
ABinderProcess_setThreadPoolMaxThreadCount(4);
auto s = ndk::SharedRefBase::make<Opal>();
AServiceManager_addService(s->asBinder().get(), name);
ABinderProcess_startThreadPool();
ABinderProcess_joinThreadPool();
// client
auto o = IOpal::fromBinder(ndk::SpAIBinder(
             AServiceManager_waitForService(name)));
if (!o->getLevel(1, &level).isOk()) ...
```

| Java | Meaning |
|---|---|
| `ServiceManager.waitForService(NAME)` | platform; `waitForDeclaredService` for HALs |
| `IOpal.Stub.asInterface(binder)` | proxy, or the object itself in the same process |
| `binder.linkToDeath(recipient, 0)` | be told when the server dies |
| `Binder.getCallingUid()` | who calls; read it before another thread |
| `Binder.clearCallingIdentity()` | act as yourself, then `restoreCallingIdentity()` |
| `RemoteCallbackList<T>` | listeners that die |

## Errors

| Error | Meaning |
|---|---|
| `DEAD_OBJECT` (-32), `DeadObjectException` | the process died |
| `FAILED_TRANSACTION` | too large, or area full: 1 MB for all calls in progress |
| `TransactionTooLargeException` | more than about 1 MB: use a file descriptor |
| `PERMISSION_DENIED` (-1) | SELinux, or a permission |
| `UNKNOWN_TRANSACTION` (-74) | older server: test `getInterfaceVersion()` |
| `BAD_TYPE` | other interface, or other stability |
| `EX_SERVICE_SPECIFIC` (-8) | your own error number |

## The driver

| Path | Meaning |
|---|---|
| `/dev/binder`, `/dev/vndbinder` | framework and AIDL HALs; vendor only |
| `/dev/hwbinder` | HIDL |
| `/dev/binderfs/binder_logs/state` | threads, objects, references (root) |
| `.../transactions` | calls in progress: read it when the system hangs |
| `.../stats` | counters of each command |
| `.../proc/PID` | one process |
| `atrace binder_driver`, `aidl` | calls on a time line, in Perfetto |

## HAL and VINTF

```
<manifest version="1.0" type="device">
  <hal format="aidl">
    <name>org.example.opal</name>
    <version>1</version>
    <fqname>IOpal/default</fqname>
  </hal>
</manifest>
```

| Path or command | Meaning |
|---|---|
| `/vendor/etc/vintf/manifest/*.xml` | HALs offered by the device |
| `/system/etc/vintf/compatibility_matrix.N.xml` | what the framework accepts |
| `m check-vintf-all`, `checkvintf` | does everything agree |
| `vintf` | on the device: the manifests as they are read |
| `atest VtsHalOpalTargetTest` | tests of a HAL |

## Rules

| Rule | Meaning |
|---|---|
| never call with a lock held | two processes can block each other |
| never call from the main thread | ANR if the server is slow |
| callbacks are `oneway` | a client must not block the server |
| limit the size of lists | `ParcelFileDescriptor` for large data |
| check the UID, not the PID | a PID is used again |
