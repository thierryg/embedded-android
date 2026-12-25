# 42-locked: the keys of the storage, and a locked device

| File           | What it does                                                                      |
|:---------------|:----------------------------------------------------------------------------------|
| `key-files.sh` | lists the encrypted keys of the storage and what protects each of them            |
| `locked.sh`    | second device: sets a PIN, tries wrong ones, restarts, looks at the locked files  |

    ./key-files.sh
    make check           # read only
    ./locked.sh          # about 2 minutes, restarts the second virtual device

No script prints a key. `locked.sh` starts the second device from its original disks, and gives them
back at the end: the PIN disappears with them.
