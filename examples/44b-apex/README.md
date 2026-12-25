# 44b-apex: a module of Android, opened, changed, installed, rolled back

| File              | What it does                                                                |
|:------------------|:----------------------------------------------------------------------------|
| `modules.sh`      | lists the active modules (APEX) and what each of them brings                |
| `make-apex.sh`    | takes `com.android.tzdata` from the device, adds a file, makes version 2    |
| `module-cycle.sh` | second device: refused modules, staged installation, rollback, no restart   |

    ./modules.sh 'android.(art|wifi)$'
    make module           # $AA_WORK/apex/com.android.tzdata-2.apex, corrupt.apex, other-key.apex
    make check            # the inventory; then the content of the module, if it exists
    ./module-cycle.sh     # about 2 minutes; restarts the second virtual device several times

`make module` downloads about 30 MB of tools of the build once (`apexer`, `avbtool`, `e2fsdroid`...),
and the keys of `com.android.tzdata`. These keys are public: they are in the source tree, and every
build that was not signed again accepts them. `corrupt.apex` has one changed byte in its file
system, under a correct signature of the archive; `other-key.apex` has an unknown AVB key.

`module-cycle.sh` starts the second device from its original disks, and gives them back at the end.
