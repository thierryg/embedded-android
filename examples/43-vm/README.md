# 43-vm: virtual machines on Android

| File               | What it does                                                                        |
|:-------------------|:------------------------------------------------------------------------------------|
| `vm-facts.sh`      | what the device supports, the files of Microdroid, the machines that run now         |
| `jni/vault.cpp`    | the payload: a small vault, which runs in Microdroid and counts the wrong tries      |
| `src/.../Main.java`| the application: starts the machine and talks to the payload with vsock              |
| `microdroid.sh`    | second device: an empty Microdroid, the vault started twice, and a look from outside |
| `guest-memory.sh`  | searches a text in the memory that crosvm gives to the guest, as root                |
| `stub.c`           | the symbols of `libvm_payload.so`, for the linker only                               |

    make check           # builds the APK, checks it, reads the state of the device
    ./microdroid.sh      # about 2 minutes, on the second virtual device

The API `android.system.virtualmachine` is not public: the application is compiled with the system
SDK, and needs the permission `MANAGE_VIRTUAL_MACHINE`. It has the level `development` too, thus
`pm grant` can give it to an application that is not signed by the platform.

The APK must contain the library without compression, and be signed with the APK signature
scheme v4 (`.idsig`): Android creates this file for the machine, which verifies each block it reads.
