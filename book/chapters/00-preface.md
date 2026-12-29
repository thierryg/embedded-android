# Preface {-}

```{=latex}
\markboth{Preface}{Preface}
```

This book is about the part of Android that applications never see: everything between the Linux kernel and the public API. It is written for the engineers who put Android into a device, whether it is a phone,
a car, a payment terminal, or a machine tool, and who must build it, start it, modify it, secure it, and maintain it for years.

## Where it comes from {- #sec-origin}

The starting point is a French course of 2014 by Thierry Gayet, *Embedded Android*: 626 slides, for Android 2.3 to 4.4 and the BeagleBone Black. A large part of it was derived from the courseware *Embedded Android* that Karim Yaghmour (Opersys) publishes under a free license,
and that he also turned into a book [@yaghmour2013]. All the subjects of the course are treated here, in new words; [appendix A](#app-slides) says where each group of slides went. A second set of slides of the same period, *Prerequisites of Android Development* (111 slides), completes it: the life cycles, the manifest, the screens, and the diagrams of the radios.

The course described a system in which `system.img` was one partition, HALs were `.so` files loaded by `system_server`, applications were executed by Dalvik, and an update replaced everything. Little of that remains. Binder, `init`, the Zygote, and `system_server` are still at the center, but
Treble has separated the hardware from the system, updatable modules have separated the system from its own version, and SELinux and Verified Boot have closed what used to be open.

::: {.history title="Boxes like this one"}
compare the course of 2014 with the present system. They also help readers who maintain an old product.
:::

## Who should read what {- #sec-readers}

You are | Read
---|---
New to the platform | Part I, then [chapter 14](#ch-running) and [chapter 15](#ch-adb) with a virtual device
Choosing how to write an application | [chapter 4](#ch-apps), [chapter 5](#ch-app-formats) to [chapter 8](#ch-kotlin): formats, languages, cross-platform frameworks, Kotlin
Building or integrating a product | Part II, Part III, [chapter 49](#ch-selinux) to [chapter 53](#ch-updates)
A developer of HALs or native daemons | Part IV, then [chapter 56](#ch-kernel)
Responsible for updates | [Chapter 39](#ch-system-apps), [chapter 53](#ch-updates), and [chapter 54](#ch-ota)
Hardening a system | [Chapter 48](#ch-security) to [chapter 51](#ch-keys), and [chapter 50](#ch-kernel-security)
A developer of the framework | Parts V and VI
Porting to a new board | Part III, [chapter 26](#ch-hal), Part VIII
Debugging a device that is slow or fails | Part IX, and [chapter 21](#ch-boottime)
Looking for sources, distributions, or vendor files | [Chapter 66](#ch-roms), and the [list of repositories](#app-repos)
Choosing between Android and another system | [Chapter 3](#ch-ecosystem), [chapter 65](#ch-variants), [chapter 67](#ch-choosing)

## Versions and sources {- #sec-versions}

The text describes Android 17 QPR2 (December 2026), and says since when each mechanism has existed. The statements come from three places, in this order: the source code of this version; the behavior of a running device of the same version; the official documentation, when it was not contradicted by the first two.
Outputs printed in the book come from the device. When something could not be verified, the text says so.

Android changes twice a year. Names of files and commands are more stable than numbers: check a limit or a duration on your version before you rely on it.

## The examples {- #sec-examples}

The programs in `examples/` are complete, documented, and tested on a real Android 17, which runs in a virtual machine (Cuttlefish) inside a container. The listings of the book are read from these files when the PDF is built. A complete source tree is not necessary:

```console
$ make deps                                  # packages (asks for sudo)
$ examples/cuttlefish/cvd.sh fetch           # images of the virtual device, 2.2 GB
$ examples/cuttlefish/cvd.sh start
$ make -C examples/18-raw-binder check
```

::: warning
**Durations measured on a virtual device are not benchmarks.** They depend on the load of the host. They show what the tools display, how to read it, and orders of magnitude. For real figures, run the same commands on your hardware.
:::

## Conventions {- #sec-conventions}

`$` is the prompt of a user, on the development machine or in `adb shell`; `#` is that of root. Long lines of output are shortened with `...`. Page numbers follow the links, for the readers of the printed version. Terms are defined in the [glossary](#glossary).

## License {- #sec-license}

The text is published under the license Creative Commons Attribution-ShareAlike 4.0 International. You may copy, modify, and sell it, if you credit the authors, mention your changes, and keep the same license. This choice follows from the courseware *Embedded Android*, copyright 2010–2014 Opersys inc., author Karim Yaghmour, which was published under CC BY-SA 3.0
and from which the course of 2014 was derived. The present text has been rewritten, and neither Opersys nor Karim Yaghmour is responsible for its content.

The examples and scripts are under the MIT license, except the kernel modules, under the GPL version 2. Extracts of the source code of Android keep their license, Apache 2.0 in most cases. Android is a trademark of Google LLC; the names of other products belong to their owners.
