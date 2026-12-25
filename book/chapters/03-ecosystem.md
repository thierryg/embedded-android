# Licenses, Releases, and Obligations {#ch-ecosystem}

The source of Android is free. The name is not, the applications of Google are not, the dates are decided by
one company, and European law now says for how long a product must be maintained. This chapter answers the
questions that come before the first line of code: what may be done with the source, what must be
given in return, which tests give which right, where the versions come from, how long they are
supported, and what a manufacturer must plan. It gives facts and definitions, checked in December
2026. It is not legal advice.

## What you may call your device {#sec-eco-compatibility}

The meanings of the word Android are so many different sets of rights. [Figure](#fig-eco-compat)
puts them in order; each step is optional.

![From the source to a certified device](figures/ch03-compat.pdf){#fig-eco-compat width=50%}

**A device based on AOSP.** Everybody may take the source, modify it, and sell the result. Nobody has
to be asked, and no test is mandatory. Dedicated machines, appliances, and several families of
consumer products are made in this way. But "Android", the word, is a [trademark]{.idx} of Google: its
use on hardware, on packaging, or in advertising is restricted to compatible devices [@eco-brand]. The
green robot is under a Creative Commons license and may be used with attribution.

**An Android-compatible device** follows the [Compatibility Definition Document]{.idx} (CDD) and
passes the [Compatibility Test Suite]{.idx} (CTS). The CDD is a text: for every version, it states what
a device MUST, SHOULD, or MAY do, by category of device: handheld, tablet, television, watch,
automotive. CTS is the program that verifies what can be verified automatically; the CTS Verifier
contains the part that needs an operator. The aim is stated by the project itself: a device is
compatible when it can run any application written with the SDK and the NDK [@eco-compat].

**A device with Google Mobile Services.** The [GMS]{.idx key="Google Mobile Services"} are the
proprietary applications and libraries of Google: Play Store, Play services, Maps, and so on. They are
the object of a contract between Google and the manufacturer; compatibility makes a device
*eligible*, no more. The requirements of this contract are not public. The names of the additional
test suites are.

| Suite | Checks | Source |
|:-------------------|:------------------------------------------------------------|:-------------------|
| [CTS]{.idx} | The public API and the CDD | AOSP |
| CTS Verifier | The same, with an operator: camera, sensors, radio | AOSP |
| [VTS]{.idx} | HALs and kernel: the vendor side of Treble | AOSP |
| CTS on GSI | CTS, with the generic system image on top of your vendor image | AOSP |
| [STS]{.idx} | The security patches are really present | For partners |
| [GTS]{.idx} | The requirements of the GMS | For partners |

: The test suites. [Chapter 64](#ch-testing) runs the first ones {#tbl-eco-suites}

For an embedded product the useful conclusion is this: even if you never ask for the name or for the
services, **run CTS and VTS**. They are the most complete description of what Android promises to an
application and requires from a HAL. A test that fails, and that you decide to ignore, is a documented
difference. A test that was never run is a surprise in the field.

## Licenses: what to give in return {#sec-eco-licenses}

Each repository, and often each directory, has its license. AOSP prefers the [Apache License
2.0]{.idx key="license!Apache 2.0"}, accepts BSD and MIT, and avoids the LGPL in user space, for reasons
that it explains: among them, the LGPL asks the manufacturer to let the user replace the library and
debug it, which many manufacturers refuse [@eco-licenses].

| | Apache 2.0 | GPL 2 | LGPL | MIT, BSD |
|:-----------------------------|:-------------------|:---------------------|:--------------------|:---------------|
| Give the text of the license | Yes | Yes | Yes | Yes |
| Publish your changes | No | Yes, to those who receive the binary | Yes, for the library | No |
| License of the rest of the program | Free | GPL, for the whole program | Free, if the library can be replaced | Free |
| Explicit patent license | Yes; ends for whoever sues | No | No | No |
| In Android | Framework, HAL interfaces | Kernel, some tools | Few components | Large part of `external/` |

: The families of licenses, in short {#tbl-eco-licenses}

For the manufacturer, the consequences are concrete:

- **Framework and HALs**: you may keep your changes and your HALs closed. The AIDL files of the
  interfaces are under Apache 2.0, so that an implementation inherits no obligation from them.
- **Kernel**: it is under the [GPL 2]{.idx key="license!GPL"}. Whoever receives the device may ask for
  the complete corresponding source of the kernel, with its configuration and the scripts that build
  it. A vendor who delivers a kernel without source puts *you* in default, because you distribute the
  device.
- **Everything**: the notices of all licenses must accompany the product. The build does this work.

The build knows the license of each module, because the `Android.bp` files declare it (module type
`license`, property `default_applicable_licenses`), and collects the texts for what is installed in each
partition in a file `NOTICE.xml.gz`. The Settings show it under "Third-party licenses". The
example `03-notice` reads this file:

```console
$ adb exec-out cat /system/etc/NOTICE.xml.gz > system.xml.gz      # and the same for the others
$ ./notice.py system.xml.gz system_ext.xml.gz product.xml.gz vendor.xml.gz | cut -c1-87
 partition      files Apache-2.0        BSD   ISC-0BSD        MIT        MPL    GPL-2.0
    system       2775       2071        126        209        734          5         44
system_ext        120         96         21         21         38         11         11
   product         85         67         30         28         44         17         17
    vendor        475        457        333        327        329          0          3
$ ./notice.py -l GPL-2.0 system.xml.gz | head -5
/system/bin/blkid e2fsprogs
/system/bin/bpftool bpftool
/system/bin/defrag.f2fs f2fs-tools
/system/bin/dnsmasq dnsmasq_v_2.51
/system/bin/dump.f2fs f2fs-tools
```

So "Android is under Apache 2.0" is not the whole truth: 44 files of `/system` cite the GPL. Most of
them are programs that the system executes and does not link: `iptables`, `ip`, `dnsmasq`, the tools
of the file systems. If you change one, you must offer its source. Read the result with care: the 17
files of `/product` appear only because the notice of the Kotlin compiler quotes the GPL, and
`libEGL_angle.so` because its notice lists the tools of its build. An automatic count starts a review;
it does not finish it.

The tree also contains the tools of a compliance process, in `build/make/tools/compliance`:
`listshare` gives the projects whose source must be shared, `checkshare` reports conflicts. The command
`m sbom` writes the [software bill of materials]{.idx key="SBOM (software bill of materials)"} of the
product in the SPDX format [@eco-sbom]. You will need it [below](#sec-eco-eu).

### Google v. Oracle {#sec-eco-oracle}

The API of Android takes the names and the organization of the classes of Java: `java.util`,
`java.io`. In 2010 Oracle, the new owner of Java, sued Google. The disputed part was about 11,500 lines
of *declarations*, from 37 packages; Google had written its own implementation. On April 5, 2021, the
Supreme Court of the United States decided, by six votes to two, that this copy was a [fair
use]{.idx key="Google v. Oracle"} [@eco-scotus-oracle]. The Court did not decide whether an API can be
protected by copyright; it assumed that it can, "for argument's sake". In the meantime, in 2016,
Android 7 had replaced the library derived from Apache Harmony by that of OpenJDK [@eco-openjdk], whose
license, GPL 2 with the *Classpath exception*, allows linking with any program.

::: {.history title="From the 2014 course"}
In 2014 the slides listed the patents of the lawsuit and presented its outcome as open. The jury had in
fact rejected the patent claims in 2012, and the copyright question ended in 2021. The course also
said that anybody could follow the development in the branch `master`. That was partly wrong then,
and is completely wrong since March 2025.
:::

## How a version is made {#sec-eco-releases}

Google develops Android in one internal branch. Since this branch must always work, a new function is
merged behind a [flag]{.idx key="aconfig flag"}, disabled by default. A release is a photograph of the
branch with a list of flags to enable: this model is called [trunk stable]{.idx} [@eco-flags]. It
explains several things that surprise a newcomer: code present but inactive in the published tree, the
release configuration in the target of `lunch` ([chapter 10](#ch-build)), and quarterly versions that
bring new functions.

![From the internal branch to your tree](figures/ch03-trunk.pdf){#fig-eco-trunk width=70%}

| Branch or tag of the manifest | Content |
|:-----------------------------------------|:---------------------------------------------------------------|
| `android-latest-release` | The newest release, and the default (`HEAD`); today it points to `android17-qpr2-release` |
| `android17-release`, `android17-qpr2-release` | One release |
| `android17-security-release` | The security patches of each month for this version |
| `android-17.0.0_r1`, `android-17.0.0_r2` | Tags: Android 17 (June), QPR2 (December) |
| `android-security-17.0.0_r1` to `_r4` | Tags of the security branch |
| `main` | Frozen: read-only since March 27, 2025. The documentation calls it `aosp-main` |
| `android-cts-17.2_r1`, `android-vts-17.2_r1` | Sources of the test suites |

: The references that matter, among the 3623 branches of the manifest repository {#tbl-eco-branches}

The calendar of a year, since 2026 [@eco-aosp-home]:

- **second quarter**: the major version, with its source;
- **third quarter**: QPR1, on the devices of Google, without source;
- **fourth quarter**: QPR2, with its source, which also contains the changes of QPR1;
- **first quarter**: QPR3, without source;
- **every month**: a security bulletin.

For your own project, this gives a simple policy. Start from a *tag*, never from a moving branch. Follow
the security branch of this version. Plan at most two integrations a year, and decide in advance which releases
you skip. The older advice, "merge `master` every week to stay close", is no longer possible.

::: warning
The branches `main` and `master` still exist on the server, and `repo init -b main` still
works. It gives a tree of March 2025, without any security patch since. Many tutorials still recommend
it.
:::

### Reading a build ID {#sec-eco-builds}

A [build ID]{.idx} identifies a build in a few characters, in the format `PVBB.YYMMDD.bbb`
[@eco-build-numbers]:

| Field | Here | Meaning |
|:--------------|:---------------|:-----------------------------------------------------------------|
| `P` | `C` | First letter of the code name of the version: Cinnamon Bun, Android 17 |
| `V` | `P` | The "vertical"; `P` is the primary platform |
| `BB` | `4A` | The branch: here that of the fourth quarter |
| `YYMMDD` | `261205` | Date of the branch, or of its last synchronization |
| `bbb` | `010` | Number of the version for this date |
| `.Cn` | absent | Correction on top of the build: `.A1`, `.B2` |

: The build ID `CP4A.261205.010` {#tbl-eco-buildid}

The first four characters, in lower case, are also the name of the release configuration, `cp4a`
(`build/release/build_config/`). Your products need a numbering of their own, in `ro.build.display.id`
for example: two different contents with the same number make every report from the field useless.

## Security patches and support lifetimes {#sec-eco-security}

Google publishes a [security bulletin]{.idx} every month, for the versions still supported: 14, 15,
16, and 17 in December 2026 [@eco-bulletin]. Partners are notified at least a month before. Each
bulletin defines two [security patch levels]{.idx key="security patch level"}. A device that declares
`2026-12-01` contains the corrections of the platform; `2026-12-05` adds those of the kernel and of the
processor vendors. The value is in `ro.build.version.security_patch`, and in the headers of the images,
where the hardware-backed keys use it to refuse a return to an older version ([chapter 51](#ch-keys)).

Since 2025 the content is unequal: a monthly bulletin contains the vulnerabilities of high risk, and
most corrections are grouped in March, June, September, and December. A short bulletin is not an
error. For a product with one update per quarter, these four months are the obvious choice.

| Component | Who maintains it | How long |
|:-------------------------------|:------------------|:----------------------------------------------------------|
| Platform version | Google | About three years and a half (Android 13: August 2022 to early 2026) |
| Mainline modules | Google | The support of Android 11 and older ended in 2025 |
| Kernel `android17-6.18` | Google | Until July 2030; branches from 6.6 on have 4 years [@arch-ack] |
| Kernel `android14-6.1` | Google | Until July 2029 |
| BSP and firmware | Processor vendor | In the contract, or nowhere |
| Your changes | You | As long as you promised |

: Who corrects what, and until when {#tbl-eco-support}

The shortest line decides. A product launched in 2027 with Android 17, sold for four years, and
maintained for five more, needs corrections until 2036. No line of the table goes that far. A change
of kernel and two or three changes of platform version must be in the plan and in the budget from the
beginning, and the contract with the processor vendor must say who delivers the BSP for them. Treble
helps on one side: the framework of a new version accepts a vendor image up to seven levels older
([chapter 2](#sec-arch-separations)).

## Contributing {#sec-eco-contributing}

A correction that you keep must be merged again at each version. A correction that the project accepted is
maintained by the project. The procedure differs from that of the Linux kernel [@eco-contribute]:

```{.seq caption="The path of an external contribution" #fig-eco-contribution}
participants: You, Gerrit, Owner at Google, Internal main
You: branch from android-latest-release, commit
You -> Gerrit: repo upload
Gerrit: license agreement signed?
Owner at Google -> Gerrit: comments, Code-Review +2
You -> Gerrit: new version of the same change
Owner at Google -> Internal main: copies the change, tests it
== months later ==
Internal main --> Gerrit: published with a release
```

Four rules avoid most refusals. The [contributor license agreement]{.idx} must be signed, by you or by
your company. Only employees of Google can approve a change. New behavior is placed behind a flag and
comes with a test. The change must be useful to other devices than yours. Corrections to projects of
`external/` belong to their original project: send them there, and they return with the next import.
Kernel changes go first to Linux ([chapter 56](#ch-kernel)).

A vulnerability is never reported in a public change, but with the form of the security team
[@eco-security-report].

## Duties in the European Union {#sec-eco-eu}

Three texts concern almost every device that contains Android and is sold in the Union. The dates and
the articles below were read in the Official Journal.

| Text | Applies to | From | Main duties |
|:---------------------------|:------------------------------|:----------------------|:------------------------------------|
| Radio equipment, delegated regulation 2022/30 [@eco-red; @eco-red2] | Radio equipment connected to the Internet, or that handles personal data or payments | Aug. 1, 2025 | Protection of the network and of personal data, against fraud; standards EN 18031 |
| Ecodesign, regulation 2023/1670 [@eco-ecodesign] | Smartphones, other mobile phones, cordless phones, tablets | June 20, 2025 | Updates for at least 5 years after the end of sale; spare parts |
| [Cyber Resilience Act]{.idx}, regulation 2024/2847 [@eco-cra] | Almost all products with digital elements | Sept. 11, 2026 (reports); Dec. 11, 2027 (the rest) | Secure design, support period, SBOM, reports |

: European texts for a connected device {#tbl-eco-eu}

The ecodesign regulation is the most precise. After the source of an update is public, the
manufacturer has four months to deliver a security update to the user, and six months for a
functional one, free of charge.

The Cyber Resilience Act (CRA) is the widest. Its articles translate almost directly into engineering
work:

| The text says | On an Android product |
|:------------------------------------------------------------|:------------------------------------------------------|
| A support period that reflects the expected use: at least five years, unless the product is used for less (art. 13) | The table of the previous section, signed by your suppliers |
| Security updates free of charge, separate from new functions where feasible (annex I) | A branch for security patches, distinct from the QPRs |
| Each security update stays available for at least ten years (art. 13) | Archive the OTA packages |
| A software bill of materials, machine-readable, for at least the top-level dependencies (annex I) | `m sbom`, plus the content of the BSP |
| No known exploitable vulnerability at the launch; secure default configuration (annex I) | Current patch level, `user` build, own keys, SELinux enforcing |
| An actively exploited vulnerability is reported within 24 hours, with more details within 72 hours (art. 14) | A person, a process, a list of the versions in the field |

: The Cyber Resilience Act read by a platform team {#tbl-eco-cra}

The duty to report applies already, and it covers products that were on the market before. Operating
systems are in the class I of the "important products" (annex III), which have a stricter assessment.
Medical devices, vehicles, and aircraft have their own regulations and are excluded. The text gives light duties
to an organization that supports an open-source project; a company that puts AOSP in a product is a
manufacturer, responsible for *all* the code of the product. An amendment that would simplify the
reports was in discussion in 2026, and no adopted text was found in December. Verify the current
version before you decide.

## Rules for applications {#sec-eco-verification}

One last rule concerns the distribution of applications. Since September 30, 2026, on *certified* devices
in Brazil, Indonesia, Singapore, and Thailand, an application from the main stores must come from a developer whose
identity is registered with Google; the extension to the world is announced for 2027
[@eco-verification]. Installations through `adb` and stores managed by a company are not concerned, and a longer
procedure, with a delay of one day, lets users accept other applications.

AOSP contains the mechanism, not the decision: `DeveloperVerifierController`, in
`frameworks/base/services/core/java/com/android/server/pm/verify/developer/`, calls a service that the
product designates in the resource `config_developerVerificationServiceProviderPackageName`. In AOSP
this resource is empty:

```console
$ adb shell cmd package get-developer-verification-service-provider
No verification service provider specified.
```

A device without GMS therefore does not check anything, unless you write this service. The
manufacturer of a closed product may use it for a policy of its own, for example to accept only the applications of a list
([chapter 33](#ch-packages)).

::: exercises
1. Run the example `03-notice` with `-l LGPL` on the notices of `/vendor`. Which component brings the
   LGPL? Is it needed in a product of the variant `user`?
2. In `Android.bp` of a project of `external/` that you know, find the declaration of its license. Which
   kinds does it name?
3. Decode the build ID of your telephone. In which quarter was its branch created? Compare it with
   the security patch level: what does the difference tell?
4. `git ls-remote https://android.googlesource.com/platform/manifest` lists the references of the
   project. Find the newest security tag of Android 16. How would you see what changed since the
   previous one?
5. A supplier delivers a BSP for Android 15 with a kernel `android14-6.1` and promises "support for two
   years". Your product will be sold from 2027 to 2030. Make the table of the lifetimes, and write three
   questions for the supplier.
6. Your product has no screen and no Play Store, and nobody will see the word Android. Which test
   suites do you run, and why?
7. A vulnerability in the Bluetooth stack is exploited, and your product was shipped with it. List,
   hour by hour, what the CRA requires, and what you must already have when the clock starts.
:::
