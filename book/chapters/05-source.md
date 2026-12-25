# Getting the Source {#ch-source}

AOSP is not one repository. It is about a thousand git repositories, a list that says how to
assemble them, and a tool, `repo`, that applies the list. This chapter explains that list, how to
download a tree or only the part you need, what is where in the tree, and how a company keeps its
own changes on top. The numbers come from the build that runs in our virtual device: Android 17
QPR2, `CP4A.261205.010`.

## A tree of a thousand repositories {#sec-source-model}

Git handles one project well. It does not handle well a tree of 250 GB in which the graphics team, the media
team, and hundreds of upstream projects work at different speeds. Android therefore keeps one
repository per component, and describes the assembly in an XML file, the
[manifest]{.idx key="repo!manifest"}. The manifest itself lives in a git repository,
`platform/manifest`, with one branch or tag per release: a tag of the manifest designates the
complete state of the source code of Android.

Four names are often confused:

| Name | What it is |
|------|------------|
| Tree, checkout | A directory with all the projects at their place, created by `repo init` and `repo sync` |
| Project | One git repository: a *name* on the server and a *path* in the tree |
| Manifest | The XML file that lists the projects, and the revision of each one |
| Superproject | A git repository that contains the same information as git submodules |

: The words of the source tree {#tbl-source-words}

Path and name differ often. `system/core` in the tree is the repository `platform/system/core` on
the server; `build/make` is `platform/build`; `trusty/kernel` is `trusty/lk/trusty`. Error
messages use sometimes the name, sometimes the path.

The [superproject]{.idx key="repo!superproject"} records in one git commit the exact commit of every project. It gives
a single identifier to the state of a whole tree, and it is the repository that Android Code Search shows.
With `--use-superproject`, `repo sync` asks it for the commits instead of asking every repository
for the head of its branch. The current documentation of AOSP turns it off, with
`--no-use-superproject` [@aosp-download].

::: {.history title="From the 2014 course"}
The course downloaded tag `android-4.4_r1.1` with a script installed in `~/bin`, on Ubuntu 12.04
with a proprietary Java 6 and Python 2.7. None of this is installed by hand anymore: the tree brings
its own compilers, JDK, Python 3, and even its own `make`. The machine needs git, `repo`, Python 3
to run `repo`, and a few base packages.
:::

## Branches, tags, and the rhythm of the releases {#sec-source-branches}

Since 2025, Android is developed in a private branch of Google and published when a release is
ready; since 2026, the source code is published twice a year, in the second and the fourth quarter
[@aosp-site-updates]. [Chapter 3](#ch-ecosystem) explains the model. The consequences for a
checkout are simple:

| Branch or tag of the manifest | Content | Use it to |
|----------|----------------|--------------|
| `android-latest-release` | Alias: always the manifest of the last release | build, contribute |
| `android17-qpr2-release` | Release branch of Android 17 QPR2 | follow the fixes of one release |
| `android-17.0.0_r2` | Tag: never changes | start a product, reproduce a build |
| `android17-security-release` | Security patches on a release | merge the monthly bulletins |
| `main` | Former development branch, no commit since April 2025 | nothing |

: The branches that matter in `platform/manifest` {#tbl-source-branches}

`android-latest-release` exists in the manifest repository and in the superproject, not in the
projects. Its file `default.xml` names the real branch, the one that you find in each project:

```xml
  <default revision="android17-qpr2-release"
           remote="aosp"
           sync-j="4" />
```

So a script that clones one project with git must ask for `android17-qpr2-release`, not for
`android-latest-release`. Likewise, a change is proposed to Gerrit against the branch named
in the `default` element.

There are more than 3000 tags in the manifest repository. The families that you meet are
`android-VERSION_rN` (platform releases), `android-security-VERSION_rN`, `android-cts-VERSION_rN` (test suite), and
`aml_*` (one Mainline module at one of its updates, see [chapter 53](#ch-updates)). The table of build numbers of AOSP
gives the build identifier that corresponds to each tag [@eco-build-numbers].

::: warning
A product starts from a **tag**, never from a branch: two checkouts of a branch, one day apart, may
be two different systems. If you must follow a branch, freeze it each time with `repo manifest -r`,
and archive the result with the images (section [Working with a Tree](#sec-source-work)).
:::

## The manifest {#sec-source-manifest}

The manifest has few elements ([figure](#fig-manifest)). `remote` gives the beginning of the URLs,
`default` gives the values that a project does not repeat, and each `project` gives a repository
and its place.

![Elements of a manifest. The dashed part is yours: it never touches the original file](figures/ch05-manifest.pdf){#fig-manifest width=88%}

Here is a project of the published manifest, complete:

```xml
  <project path="build/soong" name="platform/build/soong" groups="pdk,tradefed,sysui-studio" >
    <linkfile src="root.bp" dest="Android.bp" />
    <linkfile src="bootstrap.bash" dest="bootstrap.bash" />
  </project>
```

It has no `revision`, so it takes the value of `default`. The `linkfile` elements explain a mystery
of the tree: the files at its root (`Android.bp`) and the directories `build/core` or `build/target` belong to no project. They are
symbolic links created by `repo sync` towards files of `build/soong` and `build/make`.

[Groups]{.idx key="repo!groups"} select subsets. A project belongs implicitly to `all`, to `name:NAME`, and to `path:PATH`;
a project of the group `notdefault` is downloaded only on request. `repo init -g` accepts a list with
exclusions: `-g default,-trusty` gives the default tree without the 27 projects of the group `trusty`.
The group `pdk` (853 projects of 1089) is the *platform development kit*, the part that device makers needed first.

When the revision of all projects is a commit instead of a branch, the manifest is *pinned*. The
build servers of Android publish such a file with each build: it is the only complete answer to the question
"which source code is in this image?". The program `manifest.py` of the examples (or its bash
version `manifest.sh`) reads it. For the image of our device:

```
$ ./manifest.py summary $AA_WORK/cvd/manifest.xml
default revision   android17-qpr2-release
projects           1089
pinned to a commit 1089
not by default     3
top directories
   549 external
   163 packages
    88 system
    79 prebuilts
    37 tools
    36 frameworks
    27 hardware
    26 device
groups
   853 pdk
   195 pdk-fs
    99 pdk-cw-fs
    56 sysui-studio
    28 tradefed
```

Half of the projects are in `external/`: counted in repositories, Android is first of all an
integration of open source components. To find the project that owns a file, take the longest
project path that is a prefix of the path of the file:

```{.python include="05-manifest/manifest.py" snippet="locate"}
```

## Downloading {#sec-source-download}

### The tool

`repo` is made of two programs. The *launcher* is the single file that you install (package `repo` of the
distribution, or a download verified with its signature). It knows how to do one thing:
`repo init` clones the complete tool in `.repo/repo`, and every other command is executed by that
copy, which updates itself. This is why an old launcher continues to work, and why each
tree has its own version of `repo`.

```
mkdir aosp && cd aosp
repo init --partial-clone --no-use-superproject \
     -u https://android.googlesource.com/platform/manifest -b android-latest-release
repo sync -c -j8
```

`repo init` only downloads the tool and the manifest: it takes seconds, and may be repeated at any
time to change the branch or an option. `repo sync` does the work, in two operations per project:
*fetch* (network) and *checkout* (disk). [The figure](#fig-repo) shows where the data go.

![What repo downloads, and where it puts it](figures/ch05-repo.pdf){#fig-repo width=92%}

The objects are stored once per *name*, and the state of the checkout once per *path*: a manifest may
place the same repository at two paths, with two revisions, and both share the objects. The directory
`.git` that you see in `system/core/` is only made of links to these two directories. Consequences: a project cannot be
moved with `mv`, and deleting `.repo/` deletes the history of everything, but not the
source files, which remain usable for a build.

### How much to download

The documentation asks for 400 GB of free disk, 250 GB for the checkout and 150 GB for one
build, and 64 GB of memory [@choose-aosp-req]. Several options reduce the download; none reduces the files of
the checkout themselves, except the choice of the groups.

| Option | Effect | Price |
|--------|--------|-------|
| `repo init --partial-clone` | Commits and trees now; old versions of the files on demand | `git log -p`, `git blame` need the network |
| `--clone-filter=blob:limit=10M` | Same, but only large files are late | More to download |
| `repo init --depth=1` | No history | No `blame`, no `merge` of another branch |
| `repo sync -c` | Only the branch of the manifest | None for a product |
| `repo sync --no-tags` | Does not fetch the tags | `git describe` fails |
| `repo init -g GROUPS` | Fewer projects | The build may miss modules |
| `repo init --reference=DIR` | Takes the objects of another tree or mirror | That directory must never disappear |
| gitiles archive | One directory, no git | No history at all |

: Options that reduce the download {#tbl-source-options}

A [partial clone]{.idx} is a feature of git: the server is asked to omit the *blobs* (contents of the files), and git asks for
the missing ones when a command needs them. The gain depends on the project. We measured one of
medium size, `platform/packages/modules/adb` (about 11,000 commits):

| Method | Size of `.git` | History |
|--------|---------|---------|
| `git clone` | 18 MB | complete, all branches |
| `git clone --single-branch --no-tags` | 16 MB | complete, one branch |
| `git clone --filter=blob:none` | 13 MB | complete, contents on demand |
| `git clone --depth=1` | 6 MB | one commit |
| archive of the server | 7 MB, compressed files only | none |

: Four ways to get one project (measured; the files themselves take 11 MB) {#tbl-source-measure}

For text the difference is modest. It is large for the repositories of `prebuilts/`, where each update of a compiler
adds binaries that git compresses badly. The authors of the manifest know it: 122 projects have the attribute `clone-depth`, with the value 1 or 2, so that their history is
never downloaded, whatever your options.

### Only one directory, without repo {#sec-source-gitiles}

To *read* AOSP, no checkout is needed. The server of the git repositories runs
[gitiles]{.idx}, which makes an archive of any directory at any revision:

```
https://android.googlesource.com/PROJECT/+archive/REVISION/DIRECTORY.tar.gz
https://android.googlesource.com/PROJECT/+/REVISION/FILE?format=TEXT        (in base64)
```

With the pinned manifest, this gives the exact sources of a binary image, one directory at a
time. All the sources quoted in this book were obtained in this way:

```{.bash include="05-manifest/manifest.sh" snippet="get"}
```

```
$ ./manifest.sh get $AA_WORK/cvd/manifest.xml packages/modules/adb/proto /tmp/adb-proto
7 files of platform/packages/modules/adb at 9a91d7d1e4a7
```

The other tool for reading is [Android Code Search]{.idx key="Code Search"}, `https://cs.android.com`: full-text and symbol
search, cross-references between Java, C++, AIDL, and Rust, history, and a direct link to each
line. The syntax is worth ten minutes: `file:system/core/init lang:cpp "SwitchRoot"`,
`class:ActivityManagerService`, `-file:test`.

### Proxies, quotas, and mirrors

`repo` runs git and Python, which both respect the variables `HTTP_PROXY`, `HTTPS_PROXY`, and
`NO_PROXY`. Avoid passwords in these variables: every program that you start inherits them.
Prefer a proxy that authenticates the machine, or a local relay.

The servers limit the traffic by IP address. In a company, where hundreds of developers share one
address, the symptom is a `repo sync` that fails with HTTP errors. The remedy of the
documentation is an authenticated access, with the URL
`https://android.googlesource.com/a/platform/manifest` and a password generated on the site: the quota is
then counted per user [@aosp-sync]. The remedy for a team is a mirror:

```
mkdir -p /srv/aosp-mirror && cd /srv/aosp-mirror
repo init -u https://android.googlesource.com/mirror/manifest --mirror
repo sync                                   # from cron, each night

repo init -u /srv/aosp-mirror/platform/manifest.git -b android-latest-release    # a client
```

A mirror contains bare repositories, laid out by name. It is larger than a tree because it contains all branches
of all projects. For most products, a mirror limited to one manifest is enough: use `--mirror` with
the manifest `platform/manifest` and the branch that you build.

## The layout of the tree {#sec-source-layout}

The first level of the tree has a stable logic: who owns the code, and in which partition of the device its result goes.

| Directory | Content | Goes mainly to |
|-----------|-----------------|---------|
| `art/` | Android Runtime: compiler, garbage collector, `dex2oat` | APEX `com.android.art` |
| `bionic/` | C library, dynamic linker | APEX `com.android.runtime` |
| `bootable/` | Recovery; `libbootloader`, with the generic bootloader (GBL) | `vendor_boot`, `recovery` |
| `build/` | `make`, `soong`, `blueprint`, `release` (flags) | host |
| `cts/`, `test/`, `platform_testing/` | CTS, VTS, other tests | host, test APKs |
| `dalvik/`, `libcore/` | DEX tools; the core Java library | APEX `com.android.art` |
| `development/`, `developers/`, `sdk/` | Development tools, samples | host |
| `device/` | One directory per product family | `vendor`, `odm`, `product` |
| `external/` | 549 imported open source projects | everywhere |
| `frameworks/` | `base` (framework, `system_server`), `native` (Binder, SurfaceFlinger), `av` | `system` |
| `hardware/interfaces/` | Definitions of the HALs in AIDL and HIDL | `system`, `vendor` |
| `kernel/` | Kernel configurations, prebuilt kernels; **not** the sources | `boot`, `*_dlkm` |
| `packages/apps`, `providers` | Applications, content providers | `system`, `system_ext`, `product` |
| `packages/modules/` | Mainline modules: Wi-Fi, Bluetooth, adb, Connectivity... | APEX |
| `prebuilts/` | Clang, Rust, Go, JDK, SDKs, build tools | host |
| `system/` | `core` (init, fastboot), `sepolicy`, `vold`, `netd`, `apex` | `system`, ramdisk |
| `toolchain/` | Profiles for the compiler | nothing |
| `trusty/` | Trusty, the trusted execution environment, and its kernel | TEE, virtual machine |
| `vendor/` | Absent from AOSP: proprietary code of the manufacturers | `vendor`, `odm` |

: First level of the tree {#tbl-source-tree}

Three rules help to find code:

1. **An interface and its implementation are rarely together.** The API of a system service is in
   `frameworks/base/core/java/android/`, its server in
   `frameworks/base/services/core/java/com/android/server/`. A HAL is described in
   `hardware/interfaces/`, implemented in `device/` or `vendor/`.
2. **Mainline has moved the code.** The Wi-Fi service is no longer in `frameworks/base` but in
   `packages/modules/Wifi`; `adb` left `system/core` for `packages/modules/adb`. If a path of a tutorial does
   not exist, look in `packages/modules`.
3. **`device/` shows complete products, `external/` complete origins.** In `external/`, a file `METADATA` gives the
   version and the origin of the import.

The tree has no source code of the Linux kernel, since it is built separately ([chapter 56](#ch-kernel)). `kernel/prebuilts/`
contains the binary images for each supported kernel: here 6.1, 6.6, 6.12, 6.18, and `mainline`,
for `arm64` and `x86_64`. The kernel of a product reaches the build as a prebuilt file, declared by
the makefiles of the device ([chapter 12](#ch-products)). In 2014 the course placed a `zImage` in the same way, by hand,
in `device/`.

The manifest also shows what is not public. `device/google/` contains Cuttlefish (`cuttlefish`), television (`atv`),
and software-defined vehicles (`sdv`), but no telephone: for a Pixel, the tree gives neither the
device configuration nor the proprietary libraries. The boards that remain in AOSP are DragonBoard, HiKey, and
Yukawa, in `device/linaro` and `device/amlogic`.

## Working with a tree {#sec-source-work}

After `repo sync`, each project is in the state *detached HEAD*, on the commit of the manifest. `repo
start` creates a topic branch in the projects that you name, and `repo` then follows the branches of
all projects together.

| Command | Effect |
|---------|--------|
| `repo start TOPIC PROJECT...` | Create a topic branch in some projects |
| `repo status`, `repo diff` | State of the whole tree (`git status` everywhere) |
| `repo sync .` | Update only the current project; rebases the topic branch |
| `repo sync -d PROJECT` | Back to the revision of the manifest; the branch is kept |
| `repo sync -l` | Checkout only, from what is already downloaded |
| `repo forall -c 'COMMAND'` | Run a command in each project: `$REPO_PATH`, `$REPO_PROJECT` |
| `repo upload` | Send the topic branches to Gerrit |
| `repo download PROJECT CHANGE/PATCHSET` | Fetch a change that is in review |
| `repo manifest -r -o FILE` | Write the pinned manifest of this tree |
| `repo diffmanifests A B` | List the commits between two manifests |
| `repo prune`, `repo abandon TOPIC` | Delete topic branches: merged, or by name |

: Commands of repo for each day {#tbl-source-repo}

Two of them deserve a place in the build script of any product. `repo manifest -r` records the state of the tree
at the time of the build. `repo diffmanifests` then says exactly what changed between the version in production
and the candidate, which is the first question of a regression, and of an auditor.

`repo upload` transforms each *commit* into a *change* on the review server
[Gerrit]{.idx}, and runs before it the checks that the project declares in `PREUPLOAD.cfg` (format of the C++, Rust, and `Android.bp` files, for example). The line `Change-Id:` in the
message of the commit identifies the change: amend the commit and upload it again, and it becomes a
new patch set of the same change. [The sequence](#fig-upload) shows the path of a contribution to AOSP; the
same tools work inside a company that has its own Gerrit.

```{.seq caption="From a local commit to a merged change" #fig-upload}
participants: Developer, repo and git, Gerrit, CI
Developer -> repo and git: repo start topic .
Developer -> repo and git: git commit -s
repo and git: hook adds the Change-Id line
Developer -> repo and git: repo upload
repo and git: runs the checks of PREUPLOAD.cfg
repo and git -> Gerrit: git push to refs/for/BRANCH
Gerrit -> CI: presubmit builds and tests
CI --> Gerrit: vote: builds, passes
Gerrit --> Developer: comments of the reviewers
Developer -> repo and git: git commit --amend, repo upload
Gerrit: Code-Review+2, then submit
```

::: note
A contributor of AOSP signs a license agreement, and only employees of Google can give the final approval
[@eco-contribute]. The change is merged in the internal branch, and reaches the public one with the
next release.
:::

## Your own changes on top of AOSP {#sec-source-product}

A product needs its own projects, modified versions of some projects of AOSP, and the possibility to take the
next release without starting again. The three usual organizations are:

| Organization | How | Good for | Weak point |
|------|------|------|-------|
| Local manifest | `.repo/local_manifests/*.xml` adds and replaces projects | Experiments, small teams, a board support package | Must be installed in each tree |
| Own manifest | Your copy of `platform/manifest`, second `remote` for your server | Products | You merge the manifest at each release |
| Full mirror fork | All projects on your server | Large companies, long support, offline work | Storage and administration |

: Three ways to maintain a derived tree {#tbl-source-fork}

A local manifest is enough to add the device of [chapter 12](#ch-products) and to replace one project:

```xml
<manifest>
  <remote name="example" fetch="https://git.example.org/" />
  <project path="device/example/opal" name="device/opal" remote="example" revision="main" />
  <remove-project name="platform/packages/apps/Launcher3" />
  <project path="packages/apps/Launcher3" name="launcher" remote="example" revision="opal-17" />
</manifest>
```

Whatever the organization, the cost of a product over ten years is the cost of its merges. These rules
keep it under control:

- **Modify few projects.** Each forked repository is a merge at each release and at each monthly bulletin. Prefer the
  extension points: overlays, `product` packages, configuration, sepolicy of the device, HALs, a system service in
  a separate jar. [Chapter 38](#ch-customizing) lists them.
- **Keep the history of AOSP.** Create your branch from the tag and merge the next tag. A tree imported as an
  archive in one commit can never be merged again.
- **Mark your changes**, with a prefix in the title of the commits. `repo forall -c 'git log --oneline
  TAG..HEAD'` then gives the complete list of the differences with AOSP.
- **Merge the security release every month**, not once per year: `android17-security-release` contains the
  patches of the bulletins, already adapted to the release.
- **Never replace a prebuilt in silence.** An unidentified binary in `prebuilts/` or `vendor/` is the
  first obstacle when one must prove what a device contains ([chapter 3](#ch-ecosystem)).

::: exercises
1. With `manifest.py find`, give the git project, the commit, and the URL of
   `frameworks/native/cmds/servicemanager/main.cpp` in the build of the device. Download only this directory.
2. Compare the manifest of the device with the one of the branch today
   (`https://android.googlesource.com/platform/manifest/+/refs/heads/android17-qpr2-release/default.xml?format=TEXT`,
   in base64). Why does `manifest.py diff` report every project? Modify the program to say something more useful.
3. Does a repository appear at two paths in this manifest? Write the command that answers. What would
   `repo` share between the two?
4. Write a local manifest that removes the 27 projects of the group `trusty`. What is the other way, without a file?
5. Clone `platform/system/logging` with `--filter=blob:none`, then run `git log -p` with
   `GIT_TRACE_PACKET=1`. When does git contact the server?
6. A colleague gives you an image without its manifest. Which properties of the running system help you to
   find the closest tag? Try on the virtual device.
:::

## Going further {#sec-source-further}

The format of the manifest and the layout of `.repo/` are described in the documentation of the tool,
`docs/manifest-format.md` and `docs/internal-fs-layout.md` [@repo-manifest-format; @repo-fs-layout]. The commands are in the reference of
AOSP [@aosp-repo-ref], and problems of synchronization in a separate page [@aosp-sync].
