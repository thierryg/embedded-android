# 17-daemons: the native processes of Android

| File | What it shows |
|---|---|
| `daemons.sh` | the services of init: pid, user, SELinux domain, class, sockets, `.rc` file |
| `logmini.c` | the protocol of logd: write to `logdw`, read from `logdr`, command on `logd` |

    ./daemons.sh                    # all the services that run
    ./daemons.sh -a '^mmd'          # also the ones that do not run
    make && make check              # on the virtual device of ../cuttlefish/cvd.sh

Expected result: `6 passed`.
