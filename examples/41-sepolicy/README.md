# 41-sepolicy: questions to the policy of a device, and a new domain

| File            | What it does                                                                       |
|:----------------|:-----------------------------------------------------------------------------------|
| `fetch.sh`      | copies the CIL files of the device, the ones that `init` would compile             |
| `who.py`        | asks: who may do it, what may this domain do, which `neverallow` forbids it        |
| `who.sh`        | the same in bash and awk                                                           |
| `ask-kernel.sh` | asks the kernel, through `/sys/fs/selinux/access`: the loaded policy, constraints included |
| `denials.sh`    | groups the refusals of the log, proposes a rule, says if a `neverallow` forbids it |
| `compile.sh`    | adds `.te` files to the policy, as Soong does, and compiles all with `secilc`      |
| `live.sh`       | second device: a daemon that is refused, its denials, its rules, three policies    |
| `aosp/`         | the domain `opald` with its contexts, as in a product                              |
| `bad.te`        | three rules that the policy of Android forbids                                     |

    ./who.sh who vold_data_file dir write
    ./who.sh never untrusted_app proc file read
    ./denials.sh                         # the log of the device; or ./denials.sh denials.txt
    ./compile.sh aosp/device/example/opal/sepolicy/private/opald.te
    EXTRA_CIL=$AA_WORK/sepolicy/build/extra.cil ./denials.sh    # with the domains just compiled
    make check                           # about 45 seconds, 30 of them for the "neverallow" rules
    ./live.sh                            # about 1 minute, on the second virtual device

`compile.sh` needs `m4` on this machine, `checkpolicy` (compiled by `../20-opal-hal/sepolicy.sh`),
and `secilc`, which it takes from the tools of the build (1 MB). The result was compared with the
policy of the device: without any file added, the compiled policy is the same, byte for byte, as
`precompiled_sepolicy`.

`aosp/` was compiled with `compile.sh`, not in a complete build. `denials.txt` is a sample written
for the test, in the format of the log.
