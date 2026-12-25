# 13-init-rc: read the init scripts in the order of init

`pull.sh DIRECTORY` copies the 160 or so `.rc` files of the device. `initrc.py` (and `initrc.sh`, the
same in bash) parses them as init does, with imports, order of the partitions, and versioned scripts
of the APEXes, and answers four questions:

    ./pull.sh /tmp/rc
    ./initrc.py /tmp/rc trigger post-fs-data     # which commands run, from which files
    ./initrc.py /tmp/rc services early_hal       # which services belong to a class
    ./initrc.py /tmp/rc sockets                  # sockets created by init, with their modes
    ./initrc.py /tmp/rc waits                    # commands that block the whole boot

`make check` compares both versions. Expected: `13-init-rc: 11 passed, 0 failed`.
