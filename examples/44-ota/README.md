# 44-ota: a real update, from the package to the reboot

| File               | What it does                                                             |
|:-------------------|:-------------------------------------------------------------------------|
| `serve.c`          | the smallest update server: one file, HTTP ranges, optional speed limit  |
| `remote-zip.sh`    | reads single members of a ZIP archive that stays on its server           |
| `make-packages.sh` | makes the packages: full, incremental, partial, complete, refused        |
| `signer.sh`        | an external signer for the payload, in the place of an HSM               |
| `ota.sh`           | the client: checks, applies, streams, cancels a package, prints the state|
| `whole-cycle.sh`   | second device: a partial package to the merge, then a version that fails |
| `ota-audit.sh`, `ota-audit.py` | what a device or a product directory needs for updates: OK or missing |
| `ota-facts.sh`, `ota-audit.rules` | the facts that the audit reads, and the rules that it applies |
| `aosp/device/example/opal` | the files of the board `opal` that enable updates                |

    make check        # server, tools, audit; with packages and a device, the answers of update_engine
    make packages     # $AA_WORK/ota/full.zip (7.5 MB) and $AA_WORK/ota/incremental.zip (36 KB)
    ./make-packages.sh --refused    # also other-source.zip, other-key.zip and older.zip
    ./make-packages.sh --signer     # also signed-outside.zip: the payload is signed by signer.sh
    ./make-packages.sh --complete   # also complete-incremental.zip, for all the partitions

`make packages` downloads about 170 MB of tools and parameters of the build, once. The packages
are *partial*: they replace one small partition, `system_dlkm`, and its vbmeta, by a version that
contains one more file. `--complete` downloads the full package of the build (1.2 GB), extracts
its images, and compares them: about 3 minutes and 5 GB of disk.

The audit:

    ./ota-audit.sh device                             # the running device
    ./ota-audit.sh product aosp/device/example/opal   # a directory of makefiles, an fstab, a policy
    ./ota-audit.sh facts FILE                         # a device that is somewhere else: FILE is
                                                      # what "sh ota-facts.sh" prints on it, as root

The files under `aosp/` belong in a source tree; they were not built with Android here.

To install one, use the second virtual device: it can be reset, and nobody else needs it.

    export CVD_NUM=2 CVD_MEM=3072 CVD_CPUS=3
    ../cuttlefish/cvd.sh start --noresume       # with the original disks
    ./ota.sh stream $AA_WORK/ota/incremental.zip
    ./ota.sh state                              # slot for next boot: _b, snapshotted
    ../cuttlefish/cvd.sh adb reboot
    ../cuttlefish/cvd.sh sh 'cat /system_dlkm/etc/opal-release'
    ./ota.sh state                              # running slot: _b, then no snapshot: merged
    ../cuttlefish/cvd.sh stop

`--noresume` gives back the original disks at the next start. With a device connected to this
machine: `AA_ADB=adb ./ota.sh ...`; it needs a `userdebug` build and a package made for it.
`whole-cycle.sh` does all this and checks each step. The times and the logs are in the book, in the
chapter "The Workflow of an OTA".
