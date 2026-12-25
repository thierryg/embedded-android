# The laboratory notebook

These scripts were written to answer one question each: what does the device really print, how long does it take, what
happens if this file is missing? Their outputs became the listings, the tables, and the warnings of the book.

They are kept as they were used. They are short, not all are general, and nobody maintains them: some expect a file made by the
previous one, an identifier of the virtual device, or sources downloaded by another script. For a tool or a test to reuse, take the
one of [`examples/`](../../examples/README.md). Read a script before you run it: several restart the second virtual device or
modify its partitions.

- A script that starts with `#!/bin/bash` runs on the workstation. It loads [`lab.sh`](lab.sh), which gives `REPO` (this
  repository), `LAB` (sources and results, `~/android-lab` by default), and `AA_WORK`.
- A script that starts with `#!/system/bin/sh` runs on the device: `adb push SCRIPT /data/local/tmp`, then
  `adb shell su root sh /data/local/tmp/SCRIPT`.
- [`docker/`](docker/) contains the first version of the image; the current one is [`examples/Dockerfile`](../../examples/Dockerfile).

## `foundations/`: Applications, Kotlin, source of AOSP

Chapters 01-04e, 54.

| Script | What it does |
|---|---|
| [`floor.sh`](foundations/floor.sh) | boot the generic kernel of Android with a user space of one program, and measure |
| [`get.sh`](foundations/get.sh) | names of the files only: a clone without the contents |
| [`mem.sh`](foundations/mem.sh) | measure memory with the framework, then without it, on the second device |
| [`sum.py`](foundations/sum.py) | summarize Java and Kotlin benchmark timings and allocated bytes for AOT, JIT and interpreter |

## `apk/`: Packages, signatures, shared libraries

Chapters 04b.

| Script | What it does |
|---|---|
| [`as.sh`](apk/as.sh) | the apksigner of the build |
| [`ex.sh`](apk/ex.sh) | check how installation reacts to two APK variants, named nopage and deflated |
| [`p3.sh`](apk/p3.sh) | check the shared library fallback to a copy inside the application, and try restorecon |
| [`rot.sh`](apk/rot.sh) | check whether an APK with a rotated signing key installs as update, and back again |
| [`sdk.sh`](apk/sdk.sh) | install an SDK library and its application, then list libraries and query their loaders |
| [`sigs.sh`](apk/sigs.sh) | create test keys, then sign an APK with key rotation lineage and source stamp using apksigner |
| [`sigs2.sh`](apk/sigs2.sh) | sign and verify APKs with minimum SDK 24, v4 signature and hybrid post-quantum signers |
| [`splits.sh`](apk/splits.sh) | install split APKs with pm install sessions, then add a feature split and check dexopt |
| [`t.sh`](apk/t.sh) | install a small test APK, start its activity, read its logcat lines, then uninstall it |
| [`try.sh`](apk/try.sh) | try each shared library flavor (jar, aar, static, service, dynamic) and print the results |
| [`try2.sh`](apk/try2.sh) | inspect static shared libraries with dumpsys, compile classpath, process maps and uninstall order |
| [`try3.sh`](apk/try3.sh) | check which signature changes pm accepts on update, including rotated and hybrid keys |

## `languages/`: Languages and cross-platform frameworks

Chapters 04c, 04d.

| Script | What it does |
|---|---|
| [`deps.py`](languages/deps.py) | list the Python standard modules that an embedded interpreter needs at startup, from imports |
| [`feeds.py`](languages/feeds.py) | Latest releases from the Atom feeds of GitHub (no API key, no personal data) |
| [`reg.py`](languages/reg.py) | Stable versions and dates from package registries |
| [`run2.sh`](languages/run2.sh) | measurement on the second device, under the lock |
| [`rz.sh`](languages/rz.sh) | list a remote zip by reading only its end (sparse local copy + unzip -v) |
| [`shot.sh`](languages/shot.sh) | start a cross-platform application, then capture a screenshot, its view hierarchy and surfaces |
| [`trees.py`](languages/trees.py) | fetch AOSP projects without contents and count source files per programming language |

## `build/`: Source, build, images, flashing

Chapters 05-10.

| Script | What it does |
|---|---|
| [`book-ramdisk.sh`](build/book-ramdisk.sh) | the commands of chapter "Images", section on boot images, exactly as printed |
| [`both.sh`](build/both.sh) | run my tests of the second device, inside one turn of the lock |
| [`bpcheck.sh`](build/bpcheck.sh) | try the check from the scratchpad |
| [`chk.sh`](build/chk.sh) | add a property to the init_boot ramdisk, repack it, and check the new contents |
| [`conf.sh`](build/conf.sh) | usage: conf.sh OUT DIR... : make policy.conf like Soong |
| [`dc.sh`](build/dc.sh) | dump the product configuration variables of an AOSP tree with ckati and dumpconfig.mk |
| [`diag.sh`](build/diag.sh) | find which init_boot the second device uses (then run the tests again) |
| [`dv.sh`](build/dv.sh) | real dumpvars on a tree of makefiles |
| [`loop.py`](build/loop.py) | Run dv.sh until no makefile is missing, fetching one file at a time |
| [`mem.sh`](build/mem.sh) | part of session 2, sourced by s2.sh: zygote client, then memory pressure on the second device |
| [`qemu-console.sh`](build/qemu-console.sh) | after qemu-ramdisk.sh: run commands in the first-stage console |
| [`qemu-ramdisk.sh`](build/qemu-ramdisk.sh) | start the GKI kernel with vendor ramdisk + generic ramdisk of an image, without disks: shows if the kernel unpacks the archives, and which build.prop init copies |
| [`rro.sh`](build/rro.sh) | enable a runtime resource overlay and compare resource values with cmd overlay and idmap2 |
| [`s1.sh`](build/s1.sh) | session 1 on the second device: boot log, USAP, crash of system_server, watchdog |
| [`s2.sh`](build/s2.sh) | session 2 on the second device: compiler filters (time, size, start of an application), watchdog |
| [`s3.sh`](build/s3.sh) | session 3 on the second device: what lmkd does when a native program eats the memory |
| [`sol.py`](build/sol.py) | computer: answers of chapter 5: projects, duplicates, and groups in the manifest of the build |
| [`steps.py`](build/steps.py) | count the build steps of a verbose build log by category, such as compile, link or dex |
| [`tools.py`](build/tools.py) | main tool of every step of a verbose.log.gz |
| [`tree.py`](build/tree.py) | check all the leaves of the hash tree of system: how long does it take? |
| [`try.sh`](build/try.sh) | computer: try-ramdisk.sh with a modified and with the original init_boot |
| [`v41.sh`](build/v41.sh) | convert compiled Java classes to DEX with D8 in release mode for API 37 |
| [`wait-boot.sh`](build/wait-boot.sh) | wait for memory, then run the boot test once |

## `sdk-adb/`: SDK, NDK, adb, fastboot

Chapters 10b, 10c, refcards.

| Script | What it does |
|---|---|
| [`a.sh`](sdk-adb/a.sh) | search the AOSP tree for SDK repository and add-on rules, and print the sample device |
| [`adb1.sh`](sdk-adb/adb1.sh) | record what adb prints for devices, features, shell exit codes, terminal modes and version |
| [`adb2.sh`](sdk-adb/adb2.sh) | test adb shell traps (stdin, quoting, exit status, line endings), push, pull and forwarding |
| [`b.sh`](sdk-adb/b.sh) | search the AOSP build system for SDK add-on rules and print the sample add-on files |
| [`c.sh`](sdk-adb/c.sh) | print the Soong SDK library code and search for API update and check targets |
| [`cli.sh`](sdk-adb/cli.sh) | run the help of sdkmanager, avdmanager, apkanalyzer, lint and retrace in a container |
| [`cli2.sh`](sdk-adb/cli2.sh) | print the help of each subcommand of the new android command line tool |
| [`cmpstub.sh`](sdk-adb/cmpstub.sh) | compare the outputs of ndkstubgen and two reimplementations on every map.txt file of AOSP |
| [`cvd-I.sh`](sdk-adb/cvd-I.sh) | run a real Android (Cuttlefish, the virtual device of AOSP) in a container |
| [`dev3.sh`](sdk-adb/dev3.sh) | time adb commands: install modes, screen capture, logcat options, wireless settings and keygen |
| [`e.sh`](sdk-adb/e.sh) | print the source of the ndkstubgen generator of AOSP |
| [`ex1.sh`](sdk-adb/ex1.sh) | print the exit status of false with adb shell, shell -x and exec-out |
| [`fb1.sh`](sdk-adb/fb1.sh) | test adb remount, disable-verity and fastboot commands in fastbootd and bootloader modes |
| [`fb2.sh`](sdk-adb/fb2.sh) | fastboot tests on the second device |
| [`fb3.sh`](sdk-adb/fb3.sh) | third pass on the second device: fastboot of the bootloader, sideload, remount -R |
| [`fb4.sh`](sdk-adb/fb4.sh) | fourth pass on the second device: writing in the fastboot of the bootloader (no unlock, which wipes) |
| [`fetch.sh`](sdk-adb/fetch.sh) | check which Google URLs give AOSP sources, build numbers, Maven metadata and documentation without account |
| [`hosthelp.sh`](sdk-adb/hosthelp.sh) | save the help text of Cuttlefish host tools and SDK tools for images and packages |
| [`loaded.sh`](sdk-adb/loaded.sh) | list which jar files metalava really loads classes from, with java -verbose:class |
| [`localrepo.sh`](sdk-adb/localrepo.sh) | publish an SDK add-on in a local HTTP repository and install it with sdkmanager |
| [`lock.sh`](sdk-adb/lock.sh) | write metalava.lock with the SHA-256 of each jar, then test fetch-metalava.sh |
| [`m.sh`](sdk-adb/m.sh) | download metalava from Google Maven and copy its libraries from the AOSP prebuilts |
| [`m2.sh`](sdk-adb/m2.sh) | run metalava for the first time in a container and generate stubs from a signature file |
| [`m3.sh`](sdk-adb/m3.sh) | add kotlin-reflect for metalava, save its help, and list the jar files that it loads |
| [`m4.sh`](sdk-adb/m4.sh) | compare metalava stubs with annotations or documentation excluded, or without nullness annotations |
| [`m5.sh`](sdk-adb/m5.sh) | generate API signature and stubs from Java sources, then check compatibility with metalava |
| [`mapstub.py`](sdk-adb/mapstub.py) | make the source of a stub library from a .map.txt, as the NDK is made |
| [`mapstub.sh`](sdk-adb/mapstub.sh) | make the source of a stub library from a .map.txt, as the NDK is made |
| [`n.sh`](sdk-adb/n.sh) | list directories of AOSP prebuilts (SDK, NDK, tools) through the Gitiles JSON interface |
| [`p.sh`](sdk-adb/p.sh) | wait for boot, check adb devices output, and search dmesg with pipefail enabled |
| [`try1.sh`](sdk-adb/try1.sh) | try many device shell commands (cmd, dumpsys, logcat, pm) and print their first lines |
| [`try2.sh`](sdk-adb/try2.sh) | commands of the card "images", on the images of the CI build |
| [`try3.sh`](sdk-adb/try3.sh) | check binder, SELinux, VINTF and fstab diagnostic commands, then search related AOSP sources |
| [`try4.sh`](sdk-adb/try4.sh) | try the profiling and memory tools of the device: simpleperf, perfetto, procrank, showmap, debuggerd |
| [`web1.sh`](sdk-adb/web1.sh) | query GitHub for license, activity and latest release of third-party Android tools |
| [`web2.sh`](sdk-adb/web2.sh) | check the HTTP status of documentation and package URLs, and latest Maven artifact versions |
| [`web3.sh`](sdk-adb/web3.sh) | fetch package and documentation pages, and query Fedora for the android-tools version |

## `native/`: Bionic, daemons, Binder, AIDL, HALs

Chapters 16-20.

| Script | What it does |
|---|---|
| [`bootcap.sh`](native/bootcap.sh) | boots the second virtual device, then restarts it twice, and keeps the logs of each boot |
| [`c-drivers.sh`](native/c-drivers.sh) | compare the Rust and C binder drivers: boot with binder.impl, then run a benchmark |
| [`c-drivers2.sh`](native/c-drivers2.sh) | Alternate the two Binder drivers on the second device, with the load of the host |
| [`c17stat.sh`](native/c17stat.sh) | count running daemons by class, user and partition of origin from a saved list |
| [`cm.py`](native/cm.py) | summarize VINTF compatibility matrices: level, HAL counts by format, and kernel versions |
| [`getsrc.py`](native/getsrc.py) | Fetch directories of AOSP at the revisions of a build manifest (gitiles archives) |
| [`q12.sh`](native/q12.sh) | inspect device-mapper, mount namespaces, init threads, SELinux policy and mounts on the device |
| [`q13.sh`](native/q13.sh) | check ODM SELinux policy, apexd properties, APEX metadata, device-mapper and loop devices |

## `runtime/`: ART, Zygote, system_server, activities, packages

Chapters 21-26.

| Script | What it does |
|---|---|
| [`21-calendar-start.sh`](runtime/21-calendar-start.sh) | device, root: cold starts of Calendar with verify and speed, interleaved |
| [`21b-dialer-profile.sh`](runtime/21b-dialer-profile.sh) | device, root: record a real profile of the Dialer, compile with it, print sizes and time |
| [`21b-dialer-start-stats.py`](runtime/21b-dialer-start-stats.py) | medians, ranges and ratios per round of the lines of 21b-dialer-start.sh |
| [`21b-dialer-start.data.txt`](runtime/21b-dialer-start.data.txt) | raw measurements |
| [`21b-dialer-start.sh`](runtime/21b-dialer-start.sh) | device, root: cold starts of the Dialer, three filters, rotating order; lines ROUND FILTER STATUS WALL_MS CPU_TICKS start.sh - cold start of the dialer with each compiler filter, i |
| [`21b-first-round-stats.py`](runtime/21b-first-round-stats.py) | medians and ranges of the lines of 21b-first-round.sh |
| [`21b-first-round.data.txt`](runtime/21b-first-round.data.txt) | raw measurements |
| [`21b-first-round.sh`](runtime/21b-first-round.sh) | device, root: first round of the loops of 21-java-bench without a profile, with one, and with the called methods dm.sh - first round of each loop in the installed package: without  |
| [`21b-format-versions-1.sh`](runtime/21b-format-versions-1.sh) | computer: version numbers of OAT, ART, VDEX and profile in the tags of AOSP |
| [`21b-format-versions-2.sh`](runtime/21b-format-versions-2.sh) | computer: the same for the files that moved, and for Dalvik |
| [`21b-jit-threshold.sh`](runtime/21b-jit-threshold.sh) | device, shell: first round with the default JIT threshold and with 1000 |
| [`22-mount-namespace.sh`](runtime/22-mount-namespace.sh) | device, root: what an application sees of /data and /storage |
| [`22-pss-growth.sh`](runtime/22-pss-growth.sh) | device, root: PSS of the children of the zygote before and after three applications |
| [`22-specialization.sh`](runtime/22-specialization.sh) | device, root: identity, capabilities, seccomp, cgroup and mounts of the zygotes and of their children |
| [`23-watchdog-setting.sh`](runtime/23-watchdog-setting.sh) | device, root: does system_server_watchdog_timeout_ms change the delay in force? 61 s only: no risk of a kill |
| [`24-anr.sh`](runtime/24-anr.sh) | device, root: block the main thread of org.example.states and collect the log of the ANR |
| [`24-launch-times.sh`](runtime/24-launch-times.sh) | device, root: seven cold starts with their event logs, for the figure of the launch |
| [`24-launch.sh`](runtime/24-launch.sh) | device, root: cold, warm and hot starts of org.example.states, with the log of the last one |
| [`25-lmkd-kills.data.txt`](runtime/25-lmkd-kills.data.txt) | raw measurements |
| [`26-install-times.sh`](runtime/26-install-times.sh) | device, shell: five installations in a row with the log |
| [`2nd-device-1.sh`](runtime/2nd-device-1.sh) | computer: second device, log of a first boot, kill of system_server, first Watchdog test session 1 on the second device: boot log, USAP, crash of system_server, watchdog |
| [`2nd-device-2-mem.sh`](runtime/2nd-device-2-mem.sh) | part of 2nd-device-2.sh; its memory test failed (push), see 2nd-device-3.sh mem.sh - part of session 2, sourced by s2.sh: zygote client, then memory pressure on the second device |
| [`2nd-device-2.sh`](runtime/2nd-device-2.sh) | computer: second device, filters on Settings, sizes, zygote client, real Watchdog kill watchdog_timeout_millis below is NOT the name of the setting (it is system_server_watchdog_ti |
| [`2nd-device-3.sh`](runtime/2nd-device-3.sh) | computer: second device, memhog against lmkd (chapter 25), second Watchdog kill (chapter 23) watchdog_timeout_millis below is NOT the name of the setting (it is system_server_watch |
| [`get-old-source.sh`](runtime/get-old-source.sh) | computer: fetch one file of AOSP at a tag get.sh PROJECT TAG PATH - one file of AOSP at an old tag, cached; prints the local name |
| [`ns.sh`](runtime/ns.sh) | compare SELinux context, capabilities, seccomp, cgroups and mounts of Zygote and application processes |
| [`r.sh`](runtime/r.sh) | run a JNI benchmark with app_process under CheckJNI, with and without JIT |
| [`solutions-1.sh`](runtime/solutions-1.sh) | device, root: checks the answers of exercises of chapters 23 to 26 |
| [`solutions-2.sh`](runtime/solutions-2.sh) | device, root: checks the answers on services and broadcasts of chapter 24 |
| [`sp.sh`](runtime/sp.sh) | observe which zygote starts each process of a test application, including zygote_next |
| [`st.sh`](runtime/st.sh) | measure Calendar startup time and compiled code size with verify and speed compiler filters |
| [`zf.sh`](runtime/zf.sh) | send raw commands to the zygote socket to ask its PID and fork an application |

## `java-history/`: History and speed of the runtime

Chapters 21b.

| Script | What it does |
|---|---|
| [`art.sh`](java-history/art.sh) | print OAT, image, VDEX, profile and DEX format versions for each Android release of ART |
| [`art2.sh`](java-history/art2.sh) | print missing ART and Dalvik format versions, and fetch old Dalvik documentation files |
| [`get.sh`](java-history/get.sh) | one file of AOSP at an old tag, cached; prints the local name |

## `framework/`: Windows, power, services, customization, graphics

Chapters 27-32.

| Script | What it does |
|---|---|
| [`cls.py`](framework/cls.py) | computer: find in the sources the class that publishes each system service |
| [`cover.py`](framework/cover.py) | computer: check that chapter 29 names every service of the device |
| [`explore31.sh`](framework/explore31.sh) | session on the second device: kiosk, fabricated overlay, boot animation |
| [`explore31b.sh`](framework/explore31b.sh) | second display, users, and a device without its interface |
| [`hold.sh`](framework/hold.sh) | hold the lock of the second device until the file "release" appears (at most 25 minutes) |
| [`map.sh`](framework/map.sh) | map each system service to its interface and to the process that hosts it |
| [`noui.sh`](framework/noui.sh) | memory and processes of a device without launcher, SystemUI, and keyboard (chapter 31) |

## `system-apps/`: The updater and the application manager

Chapters 31b.

| Script | What it does |
|---|---|
| [`am1.sh`](system-apps/am1.sh) | test an application manager with a policy file that suspends and requires packages |
| [`diag.sh`](system-apps/diag.sh) | second device: which boot broadcasts reach the two applications after a real restart? |
| [`fbtest.sh`](system-apps/fbtest.sh) | fastboot through cvd.sh, on the second device |
| [`lanes.sh`](system-apps/lanes.sh) | run the tests of the examples, keep one log for each, and print a summary |
| [`limits-variants.sh`](system-apps/limits-variants.sh) | which line of examples/41b-confine/limits.rc prevents init from starting the service? Installs one service with all the lines, one without each line, and one with each line alone,  |
| [`session2.sh`](system-apps/session2.sh) | one session of the second device: the boot broadcasts of the two applications, then the fastboot modes |
| [`session3.sh`](system-apps/session3.sh) | second device: enlarge the log during the boot (chapter 14), and "cvd.sh log" with two devices |
| [`session4.sh`](system-apps/session4.sh) | does "logcat -G" just after the restart keep the first lines of the boot? (chapter 14, second device) |
| [`up1.sh`](system-apps/up1.sh) | test an updater application against a local release server, with screenshot and scheduled job |

## `hardware/`: Audio, media, camera, network, telephony, sensors, storage

Chapters 33-39.

| Script | What it does |
|---|---|
| [`build.sh`](hardware/build.sh) | draft build and page images |
| [`clean39.sh`](hardware/clean39.sh) | forget a test adopted volume and remove its leftover encryption key directories |
| [`clean39b.sh`](hardware/clean39b.sh) | remove the leftover vold volume key files of a test adopted volume |
| [`conflict.sh`](hardware/conflict.sh) | play through the audio HAL while another program uses audioserver, 8 times |
| [`end.sh`](hardware/end.sh) | check that no test file, module, package or loop device remains on the device |
| [`gadget-try.sh`](hardware/gadget-try.sh) | try: ACM + mass storage gadget on dummy_udc.0 |
| [`im.sh`](hardware/im.sh) | run idle maintenance, then print f2fs segments, storage services and persistent data block |
| [`inj.sh`](hardware/inj.sh) | inject motion and rotation into the virtual sensors and read the values back |
| [`l2.sh`](hardware/l2.sh) | investigate a leftover loop device: modules, disks, mounts, kernel messages and file inode |
| [`l3.sh`](hardware/l3.sh) | find what still holds a leftover loop device: holders, device-mapper, volumes and open files |
| [`l4.sh`](hardware/l4.sh) | remove the leftover encrypted mapping and loop device when no process mounts it |
| [`l5.sh`](hardware/l5.sh) | find the mount point of a leftover adopted volume and the processes that use it |
| [`l6.sh`](hardware/l6.sh) | unmount the leftover volume from data_mirror, then remove its mapping and loop device |
| [`l7.sh`](hardware/l7.sh) | remove the empty data_mirror directories of the leftover volume |
| [`lat.sh`](hardware/lat.sh) | measure AAudio low latency and underruns twelve times, with the media.aaudio dump |
| [`left.sh`](hardware/left.sh) | check the device for leftovers of the hardware tests: files, modules, mounts and settings |
| [`loc.sh`](hardware/loc.sh) | test a mock location provider and a synchronized vibration with cmd location and vibrator_manager |
| [`loc2.sh`](hardware/loc2.sh) | add a mock location provider and read its state and event log in dumpsys location |
| [`low.sh`](hardware/low.sh) | force the low storage state, try an installation, and list the biggest writers from storaged |
| [`mp.sh`](hardware/mp.sh) | check which owner MediaStore records for files created by root and by shell |
| [`mp2.sh`](hardware/mp2.sh) | compare MediaStore database rows with file ownership, project quota attributes and FUSE state |
| [`ns.sh`](hardware/ns.sh) | compare the storage mounts seen by SystemUI, MediaProvider and ExternalStorage processes |
| [`q.sh`](hardware/q.sh) | find which processes host the sensor, location and USB services, with their features |
| [`q2.sh`](hardware/q2.sh) | test concurrent sensor readers and a dummy USB gadget with two serial ports |
| [`q34.sh`](hardware/q34.sh) | list codec processes with their sandbox, SELinux context and media configuration files |
| [`q34b.sh`](hardware/q34b.sh) | print the dumps of media resource manager, extractor and codec metrics |
| [`q35.sh`](hardware/q35.sh) | list camera service state, processes, video devices and files of the emulated camera HAL |
| [`q36.sh`](hardware/q36.sh) | print network state: BPF pins, ethernet, routes, Wi-Fi, iptables and netd |
| [`sc.sh`](hardware/sc.sh) | test what an application user can read and write in shared storage, then clean up |
| [`sd.sh`](hardware/sd.sh) | list the UIDs that write most according to storaged, and count volume records |
| [`small.sh`](hardware/small.sh) | list the dumps and commands of context hub, vibrator, lights, infrared and power |
| [`st.sh`](hardware/st.sh) | survey storage: df, mounts, volumes, vold processes, fstab, properties and permissions |
| [`sy.sh`](hardware/sy.sh) | print the options of the device sync and umount commands |
| [`t33.sh`](hardware/t33.sh) | run the AAudio tone example with low latency, exclusive, capture and power saving options |
| [`t33b.sh`](hardware/t33b.sh) | request exclusive AAudio low latency mode and read the audio messages in logcat |
| [`t33c.sh`](hardware/t33c.sh) | list and play through the audio HAL with the halplay example, then read its logs |
| [`t33d.sh`](hardware/t33d.sh) | observe ALSA parameters, AudioFlinger tracks, AAudio state and real-time threads during playback |
| [`t33e.sh`](hardware/t33e.sh) | list the real-time or high priority audio threads while two tones play |
| [`t33f.sh`](hardware/t33f.sh) | play a generated WAV file with tinyplay and read the ALSA stream status |
| [`t34.sh`](hardware/t34.sh) | encode and decode a test clip with MediaCodec in several video formats and sizes |
| [`t34b.sh`](hardware/t34b.sh) | run the MediaCodec clip example and collect its exit status and codec logs |
| [`t34c.sh`](hardware/t34c.sh) | build a debug copy of clip.c that prints input format, buffer size and stride |
| [`t34d.sh`](hardware/t34d.sh) | investigate a blocked clip process with wchan, debuggerd stacks, top and logcat |
| [`t34e.sh`](hardware/t34e.sh) | run the ClearKey DRM decryption example on a test clip, with and without option -n |
| [`t34f.sh`](hardware/t34f.sh) | compare video codecs and decoders, then observe codec resources and DMA buffers during a run |
| [`t35.sh`](hardware/t35.sh) | capture a burst of camera frames and pull one JPEG file |
| [`t35b.sh`](hardware/t35b.sh) | compare two ways to copy a JPEG, then dump camera state during a burst |
| [`t35c.sh`](hardware/t35c.sh) | dump camera service requests, thread priorities and DMA buffers during repeated bursts |
| [`t35d.sh`](hardware/t35d.sh) | watch camera metadata, mute the camera, and try unsupported capture sizes |
| [`t35e.sh`](hardware/t35e.sh) | test long exposure, unreleased images and two concurrent camera clients with modified burst builds |
| [`t36.sh`](hardware/t36.sh) | read netd BPF maps and check that blocking an application network stops its ping |
| [`t36b.sh`](hardware/t36b.sh) | check background network rules per UID with ping and nc, and local network permissions |
| [`t36c.sh`](hardware/t36c.sh) | run the lan subcommand of the netmaps BPF map reader |
| [`t36e.sh`](hardware/t36e.sh) | plug a simulated ethernet cable, set a static address, and observe routes after unplug |
| [`t36f.sh`](hardware/t36f.sh) | plug a simulated ethernet cable and test nc inside its network namespace |
| [`t36o.sh`](hardware/t36o.sh) | print BPF network maps, routing rules, connectivity diagnostics and data saver state |
| [`t37.sh`](hardware/t37.sh) | send AT commands to the simulated modem and read the radio log |
| [`t37b.sh`](hardware/t37b.sh) | simulate an incoming SMS and call, check telephony state, then delete the records |
| [`t37c.sh`](hardware/t37c.sh) | disable then enable mobile data, record the radio log, and check connectivity |
| [`t37d.sh`](hardware/t37d.sh) | test long SMS, concurrent AT access and a signal strength change on the simulated modem |
| [`t37g.sh`](hardware/t37g.sh) | toggle airplane mode, record the radio log, and print the state of other radios |
| [`try.sh`](hardware/try.sh) | push a script, run it as root, remove it |
| [`v2.sh`](hardware/v2.sh) | check f2fs tools and the vivid virtual video driver: parameters, udev rules and users |
| [`v4l.sh`](hardware/v4l.sh) | check which video capture kernel options, device nodes, modules and tools exist |
| [`vd.sh`](hardware/vd.sh) | create a virtual disk, format it as public volume, and follow vold with sm |
| [`vp.sh`](hardware/vp.sh) | adopt a virtual disk as private storage, move an application there, then forget it |
| [`vv.sh`](hardware/vv.sh) | load the vivid module and capture frames with v4l2-ctl |
| [`vv2.sh`](hardware/vv2.sh) | capture vivid frames at 25 per second and print buffer timestamps and controls |
| [`wifi.sh`](hardware/wifi.sh) | enable Wi-Fi, scan, connect to VirtWifi, and print routes and network agents |
| [`wifi2.sh`](hardware/wifi2.sh) | forget the Wi-Fi network, disable Wi-Fi, and check the default network |

## `security-ota/`: Security, keys, virtualization, OTA, APEX

Chapters 40-44b.

| Script | What it does |
|---|---|
| [`count.py`](security-ota/count.py) | count the system calls that the bionic seccomp policy allows to applications, from its lists |
| [`cow.sh`](security-ota/cow.sh) | format of the COW files, cleanup action, ublk selection |
| [`dev1.sh`](security-ota/dev1.sh) | read-only questions about updates to the shared device Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`dev40.sh`](security-ota/dev40.sh) | read-only outputs for chapter 40 Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`exp1.sh`](security-ota/exp1.sh) | refusals, incremental update by streaming, reboot, merge (second device) Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`exp2.sh`](security-ota/exp2.sh) | incremental by streaming, reboot, merge; interrupted full update; cancel; bad slot Environment: REPO is the directory of the repository, AA_WORK the working directory of the exampl |
| [`exp3.sh`](security-ota/exp3.sh) | the complete package of the build (1.19 GB), streamed, installed, merged Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`exp4-apex.sh`](security-ota/exp4-apex.sh) | launch the APEX module cycle example of the repository |
| [`exp4-locked.sh`](security-ota/exp4-locked.sh) | launch the locked device example of the repository |
| [`exp4-sepolicy.sh`](security-ota/exp4-sepolicy.sh) | launch the live SELinux policy example of the repository |
| [`exp4-verity.sh`](security-ota/exp4-verity.sh) | launch the dm-verity example of the repository |
| [`exp4-vm.sh`](security-ota/exp4-vm.sh) | launch the Microdroid virtual machine example of the repository |
| [`exp4.sh`](security-ota/exp4.sh) | the remaining experiments of author G on the second device, one start for all |
| [`exp5.sh`](security-ota/exp5.sh) | second runs of the experiments named in exp5.list, on the second device |
| [`exp6.sh`](security-ota/exp6.sh) | third run of the SELinux experiment (chapter 41), without the limit of the audit messages |
| [`exp7.sh`](security-ota/exp7.sh) | last run of the SELinux experiment (chapter 41), without the limit of the audit messages |
| [`fetch.sh`](security-ota/fetch.sh) | take from the archives of the build only the members that the tests need Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`gen.sh`](security-ota/gen.sh) | generation of a package: ota_from_target_files and delta_generator |
| [`gen2.sh`](security-ota/gen2.sh) | how the difference is computed |
| [`gkirel.sh`](security-ota/gkirel.sh) | images of three GKI releases Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`head.sh`](security-ota/head.sh) | first bytes of the real full package, analyzed with the example Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`look.sh`](security-ota/look.sh) | start the vault on the shared device for 25 seconds, and search its code in the memory of crosvm Environment: REPO is the directory of the repository, AA_WORK the working directory |
| [`mkbad.sh`](security-ota/mkbad.sh) | packages that the device must refuse Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`mkimg.sh`](security-ota/mkimg.sh) | build a system_dlkm image (erofs + hash tree) as build_image.py does Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`mkimg2.sh`](security-ota/mkimg2.sh) | build a system_dlkm image (erofs + hash tree) as build_image.py does Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`mkota.sh`](security-ota/mkota.sh) | version 2 of system_dlkm, its vbmeta, two target-files directories, three packages |
| [`mkota2.sh`](security-ota/mkota2.sh) | target-files directories tf1 and tf2, and the packages Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`mkv2.sh`](security-ota/mkv2.sh) | make "version 2" of system_dlkm (one more file) and packages from it |
| [`pol.sh`](security-ota/pol.sh) | copy the policy of the device Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`proto.sh`](security-ota/proto.sh) | field numbers of the manifest |
| [`rb.sh`](security-ota/rb.sh) | does verify_image compare the rollback indexes of a chain? (exercise 2 of chapter 42) Environment: REPO is the directory of the repository, AA_WORK the working directory of the exa |
| [`real.sh`](security-ota/real.sh) | incremental payload sizes between real releases of the kernel partitions Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |
| [`rzip.py`](security-ota/rzip.py) | list or extract members of a remote ZIP with ranged GET requests |
| [`sigsys.sh`](security-ota/sigsys.sh) | who handles SIGSYS in an application |
| [`t40a.sh`](security-ota/t40a.sh) | print SELinux context, UID, capabilities, seccomp and mount namespace of main system processes |
| [`t40b.sh`](security-ota/t40b.sh) | survey permissions, roles, app ops, hardening properties and advanced protection |
| [`try.sh`](security-ota/try.sh) | the platform policy, as Soong builds it |
| [`ue1.sh`](security-ota/ue1.sh) | extracts of update_engine for the chapter on updates |
| [`ue2.sh`](security-ota/ue2.sh) | ApplyPayload, timestamp checks, source hash, minor versions |
| [`ver40.sh`](security-ota/ver40.sh) | verify the statements of chapter 40 Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples |

## `kernel-security/`: LSMs, namespaces, cgroups

Chapters 41b.

| Script | What it does |
|---|---|
| [`ex.sh`](kernel-security/ex.sh) | check what happens when the order of the confinement steps changes, with two variants |
| [`find1.sh`](kernel-security/find1.sh) | search AOSP for uses of Landlock, namespaces, minijail and LSM configuration |
| [`find2.sh`](kernel-security/find2.sh) | search AOSP for namespaces, minijail, crosvm sandbox, kernel sysctls and security tests |
| [`find3.sh`](kernel-security/find3.sh) | read how init and libprocessgroup create cgroups and set memory limits |
| [`find4.sh`](kernel-security/find4.sh) | search the framework for process freezing, compaction and cgroup calls |
| [`find5.sh`](kernel-security/find5.sh) | print the source sections that implement process groups, task profiles and freezing |
| [`find6.sh`](kernel-security/find6.sh) | search for cgroup BPF programs, crosvm sandbox, network namespaces and init rc confinement options |
| [`find7.sh`](kernel-security/find7.sh) | read the kernel LSM hooks for file open, the SELinux checks and the AVC sizes |
| [`gate.sh`](kernel-security/gate.sh) | run the BPF gate example attached to a cgroup on the device |
| [`leak.sh`](kernel-security/leak.sh) | check that a cgroup memory limit kills a process that allocates without end |
| [`more.sh`](kernel-security/more.sh) | run the Docker check-config script on a kernel config, and read LSM references |
| [`more2.sh`](kernel-security/more2.sh) | inspect device cgroups, cpusets and seccomp policies, and list system processes under seccomp |
| [`more3.sh`](kernel-security/more3.sh) | check GKI hardening options, LSM structures, process limits and freezer timeout values |
| [`pol.sh`](kernel-security/pol.sh) | search the SELinux policy for rules on perf, BPF, io_uring, ptrace, modules and cgroups |

## `kernel-debug/`: Kernel, porting, debugging, tracing, performance

Chapters 45-52.

| Script | What it does |
|---|---|
| [`ackdiff.py`](kernel-debug/ackdiff.py) | used by ackdiff.sh: stream the archive, keep the files that differ or are new |
| [`ackdiff.sh`](kernel-debug/ackdiff.sh) | download the kernel of the device and Linux 6.18.32, and compare them |
| [`bench-copy.sh`](kernel-debug/bench-copy.sh) | version of 47-filesystems/bench.sh that made the table of the book |
| [`build73.sh`](kernel-debug/build73.sh) | build a small Linux 7.3.11. Used by: ch |
| [`checkall.sh`](kernel-debug/checkall.sh) | run "make check" in the examples of chapters 45 to 50. Used by: all these examples |
| [`commits.sh`](kernel-debug/commits.sh) | fetch the commits only of android17-6.18, and count the prefixes of the subjects |
| [`cts.sh`](kernel-debug/cts.sh) | run one command of cts-tradefed in the container of the shared device, offline |
| [`cvd2a.sh`](kernel-debug/cvd2a.sh) | load opal.ko in the second device, and test it |
| [`dd.sh`](kernel-debug/dd.sh) | show the Android part of one kernel file |
| [`dm.sh`](kernel-debug/dm.sh) | load and unload opal.ko on the shared device, and read the kernel log |
| [`draft.sh`](kernel-debug/draft.sh) | build the draft of my nine chapters and list its problems |
| [`dstat.py`](kernel-debug/dstat.py) | lines added and removed by directory, from the result of ackdiff.sh |
| [`dtop.py`](kernel-debug/dtop.py) | largest changes of the list made by dstat.py |
| [`excerpt.py`](kernel-debug/excerpt.py) | make the short bugreport of the tests from a complete one |
| [`fds.sh`](kernel-debug/fds.sh) | who has files open on the mount of the project (read only) |
| [`getk.sh`](kernel-debug/getk.sh) | fetch the parts of kernel/common used in the text, at the commit of the device |
| [`glog.sh`](kernel-debug/glog.sh) | print the last commits of a path |
| [`hd.sh`](kernel-debug/hd.sh) | print the header comments of source files that the Android kernel adds |
| [`hv2.sh`](kernel-debug/hv2.sh) | load the module that uses a vendor hook in the kernel of ack-kernel.sh, in QEMU. Usage: hookvm.sh MODULE.ko |
| [`k.sh`](kernel-debug/k.sh) | make with the Clang of the NDK, in the tree for external modules |
| [`k49.sh`](kernel-debug/k49.sh) | second device: provoke a kernel panic, then read pstore, the boot reason and DropBox |
| [`kc.sh`](kernel-debug/kc.sh) | list the configuration options that exist only in the Android tree |
| [`night2.sh`](kernel-debug/night2.sh) | second device: the complete nightly job, with its boot and its end |
| [`nohal.sh`](kernel-debug/nohal.sh) | second device: remove one HAL package at a time, restart, record what stops |
| [`nohal2.sh`](kernel-debug/nohal2.sh) | the same with 33 packages in one restart; the feature file of the NPU stays, no boot |
| [`nohal3.sh`](kernel-debug/nohal3.sh) | the same without the feature file of the NPU, then gatekeeper alone, then KeyMint alone |
| [`probe1.sh`](kernel-debug/probe1.sh) | on the device, as root: DMA-BUF, wakelocks, PSI, scheduler, freezer, BPF, LSM. Used by: ch |
| [`q1.sh`](kernel-debug/q1.sh) | print the kernel source of android_rvh_probe_register with its surrounding comments |
| [`q10.sh`](kernel-debug/q10.sh) | count and sample Android kernel commit subjects by topic, such as sched, binder or f2fs |
| [`q11.sh`](kernel-debug/q11.sh) | read vendor hooks, KABI reserve macros, debug_kinfo, dm-bow and ublk users in sources |
| [`q12.sh`](kernel-debug/q12.sh) | read the sources of wakelocks, wakeup reasons, suspend service and CPU time accounting |
| [`q13.sh`](kernel-debug/q13.sh) | check which old Android kernel features remain in the sources, and hardening options |
| [`q14.sh`](kernel-debug/q14.sh) | read sources of lmkd, mmd, Rust binder, ashmem, dma-buf statistics and GCMA |
| [`q15.sh`](kernel-debug/q15.sh) | read Android kernel changes to cgroups and PSI, and related users in AOSP |
| [`q2.sh`](kernel-debug/q2.sh) | check which old and new driver APIs still exist in the Linux 7.3 headers |
| [`q3.sh`](kernel-debug/q3.sh) | search AOSP for HAL implementations that use LED, IIO, GPIO and input kernel interfaces |
| [`q4.sh`](kernel-debug/q4.sh) | check module alias loading, kernel driver APIs, IIO driver sizes and GPIO config options |
| [`q48.sh`](kernel-debug/q48.sh) | list VINTF treble tests and summarize crashes in boot logs with a HAL removed |
| [`q48b.sh`](kernel-debug/q48b.sh) | extract the cause of each boot failure from the logs of removed HAL trials |
| [`q5.sh`](kernel-debug/q5.sh) | search AOSP for EROFS compression options, fstab files and zoned storage support |
| [`q6.sh`](kernel-debug/q6.sh) | read how vold formats f2fs, and the userdata entry of the Cuttlefish fstab |
| [`q7.sh`](kernel-debug/q7.sh) | print a VINTF compatibility matrix and count its required and optional HALs |
| [`q8.sh`](kernel-debug/q8.sh) | find how libvintf and its documentation treat optional HALs in compatibility matrices |
| [`q9.sh`](kernel-debug/q9.sh) | read Android kernel changes to FUSE, incfs, f2fs, netfilter, USB, binder and SELinux |
| [`qdbg.sh`](kernel-debug/qdbg.sh) | QEMU without a console: find where the kernel compiled with GCC 11 stops |
| [`quiet.sh`](kernel-debug/quiet.sh) | wait for a quieter machine, then run bench-copy.sh |
| [`rzip.py`](kernel-debug/rzip.py) | read a file inside a remote zip archive with range requests |
| [`sol.sh`](kernel-debug/sol.sh) | on the device, as root: sectors written by dd, with and without fsync; origin of modules |
| [`step.sh`](kernel-debug/step.sh) | build an out-of-tree kernel module step by step and print its modinfo |
| [`stopfirst.sh`](kernel-debug/stopfirst.sh) | wait until the 7th HAL (boot) is measured and restored, stop my first script, then queue the second run |
| [`tl.sql`](kernel-debug/tl.sql) | time line of the start of the application, for the figure |
| [`urls.sh`](kernel-debug/urls.sh) | check that every address of the links and of the bibliography answers |
| [`v1.sh`](kernel-debug/v1.sh) | count the reserved fields, the hooks and the lines of the drivers |
| [`v2.sh`](kernel-debug/v2.sh) | look for the version of each feature in the pages of kernelnewbies.org |
| [`vm.sh`](kernel-debug/vm.sh) | compile opal.ko and test it in QEMU with the GKI image |
| [`vm73.sh`](kernel-debug/vm73.sh) | start a program in the small Linux 7.3.11 with QEMU. Used by: ch |
| [`wait.sql`](kernel-debug/wait.sql) | first version of the query of the waits of the main thread |
| [`waitnight.sh`](kernel-debug/waitnight.sh) | wait until the nightly run on the second device is finished |
| [`when.sh`](kernel-debug/when.sh) | ask kernel.org in which version a file appeared or disappeared |
| [`when2.sh`](kernel-debug/when2.sh) | the same for other files |
| [`wrapc.py`](kernel-debug/wrapc.py) | rewrap the comment blocks and docstrings that have lines longer than 97 |

## `roms/`: Repositories and ROMs

Chapters 53b, 92.

| Script | What it does |
|---|---|
| [`chk.sh`](roms/chk.sh) | print the final HTTP status of each URL read on stdin |
| [`gl.sh`](roms/gl.sh) | last commit of REPO REF on android.googlesource.com, from lines "repo ref" |
