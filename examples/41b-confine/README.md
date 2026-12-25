# 41b-confine: confine a program, and measure the security of a kernel

Four independent parts, for the chapter "Securing the Kernel".

## confine: a program that confines itself

`confine.c` applies five mechanisms, one after the other: cgroup, namespaces, privileges
(capabilities, UID, `no_new_privs`), Landlock, seccomp. After each step it tries 13 operations
and prints what the kernel answers. Root is needed for the first two steps only.

    make
    ../cuttlefish/cvd.sh sh '/data/local/tmp/confine /data/local/tmp/opal.d'    # after a push

It removes its directory and its cgroup at the end.

## secstate: the security state of a device

`secstate.py` and `secstate.sh` have the same options and the same output. They run `snapshot.sh`
on the device, as root, and print: the active security modules, the options of the kernel and the
sysctls that differ from `expected.txt` (the advice of the Kernel Self-Protection Project, with
what Android does instead), the namespaces, the privileges and the cgroups.

    ./secstate.py                       # the running device
    ./secstate.sh --save before.txt     # and keep the raw data
    ./secstate.sh before.txt            # report from the raw data

## lsmlab: one daemon, six security modules

`lsmlab/lab.sh` boots the kernel of a distribution in QEMU, once per module, and runs the same
daemon under a policy that says the same thing: `selinux.opald`, `apparmor.opald`, `smack.opald`,
`tomoyo.opald`, and Landlock in `opald.c`. The kernel of Android does not contain AppArmor, Smack
and TOMOYO: this is the only way to try them. Nothing is changed on the host, nothing runs as root.

    lsmlab/lab.sh --fetch               # 17 MB, once
    lsmlab/lab.sh                       # the table, 10 s
    lsmlab/lab.sh --log apparmor        # what the module logged
    lsmlab/lab.sh --boot selinux,apparmor

This kernel is the one of Ubuntu, with its patches: it accepts SELinux and AppArmor together.
Mainline Linux does not. The SELinux policy is a toy: one page, which allows everything to
the other processes.

## bpf: a security module for one cgroup

`bpf/gate.bpf.c` refuses `execve()`, and `connect()` to another port than 443, to the processes of
one cgroup. `bpf/gate.c` loads and attaches it. `lsmlab/lab.sh --gate` shows it at work. On the GKI
the programs are loaded, but the kernel answers `EBUSY` when they are attached: BPF replaces an
instruction that only exists with `CONFIG_FUNCTION_TRACER`.

## limits.rc: the limits that init applies

`test-limits.sh` installs two services on the *second* virtual device and restarts it. It is not part of `make check`.

- `opal_leak` has the keywords `memcg.*`. The script checks that `init` refuses it, sets the property
  `ro.config.per_app_memcg`, starts it again, checks its cgroup, capabilities, limits, and mount
  namespace, and waits until the kernel kills it.
- `opal_small` has the same limit without the property: `init` writes it into the group of the UID.

Expected result: `14 passed, 0 failed`.

    make check                          # everything else, less than one minute
