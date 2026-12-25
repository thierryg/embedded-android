---
title: Source and build
subtitle: repo, envsetup, lunch, m, Soong, flags
version: Android 17, December 2026
number: 5
size: 8.2
---

## repo: get the tree

| Command | Meaning |
|---|---|
| `repo init -u URL -b BRANCH` | choose the manifest: a few seconds, may be repeated |
| `repo init --partial-clone` | contents of old versions on demand |
| `repo init --depth=1` | no history at all |
| `repo init --reference=DIR` | take objects from another tree or mirror |
| `repo init --mirror` | make a mirror for a team |
| `repo init -m FILE.xml` | another manifest, for example a pinned one |
| `repo sync -c -j8` | download the current branch only, then checkout |
| `repo sync -n`, `-l` | network part only; local part only |
| `repo sync -d PROJECT` | back to the revision of the manifest |
| `repo sync --force-sync` | replace a project whose origin changed |
| `repo sync --fail-fast`, `--prune` | stop at the first error; delete merged topics |

```
repo init --partial-clone --no-use-superproject \
  -u https://android.googlesource.com/platform/manifest \
  -b android17-qpr2-release
```

## repo: work in the tree

| Command | Meaning |
|---|---|
| `repo start TOPIC .` | topic branch in this project |
| `repo status`, `repo diff` | state of all projects |
| `repo upload --cbr .` | current branch to Gerrit; `-n` dry run, `-w` in progress |
| `repo download PROJECT 123456/2` | fetch a change in review; `-c` cherry-pick |
| `repo rebase`, `repo abandon TOPIC` | topics: follow upstream; delete |
| `repo forall -c 'git ...'` | with `$REPO_PATH`, `$REPO_PROJECT`, `$REPO_RREV` |
| `repo grep PATTERN`, `repo list -p` | search; paths of the projects |
| `repo manifest -r -o FILE` | pinned manifest: keep one per build |
| `repo diffmanifests A.xml B.xml` | commits between two builds |
| `.repo/local_manifests/*.xml` | your projects: `<project>`, `<remove-project>` |

## Environment

| Command | Meaning |
|---|---|
| `. build/envsetup.sh` | in bash or zsh, in each terminal |
| `lunch PRODUCT RELEASE VARIANT` | also `PRODUCT-RELEASE-VARIANT` |
| `lunch PRODUCT` | release `trunk_staging`, variant `eng` |
| `list_products`, `list_releases`, `list_variants` | possible values |
| `leftovers`, `printconfig` | choose the previous target again; show it |
| `tapas APP arm64 userdebug` | an application without a product |
| `banchan APEX arm64` | an APEX module without a product |
| `get_build_var NAME` | value of a variable of the product |
| `croot`, `godir FILE`, `gomod MODULE` | go to the top, a file, a module |
| `pathmod`, `outmod`, `dirmods`, `allmod` | directory, outputs, modules; `refreshmod` first |
| `cgrep jgrep ktgrep rsgrep pygrep` | search in C, Java, Kotlin, Rust, Python |
| `mgrep resgrep mangrep sepgrep owngrep` | build files, resources, manifests, policy, OWNERS |

Variants: `user` is sold; `userdebug` adds root and debug tools; `eng` is for work on the platform, slower.

## Build

| Command | Meaning |
|---|---|
| `m` | the product: modules and images |
| `m MODULE...`, `mm`, `mmm DIR` | modules by name; of this directory; of another |
| `m nothing` | read and check all `Android.bp` files |
| `m sync` | everything but the images, for `adb sync` |
| `m systemimage`, `m bootimage` | also `vendorimage`, `vendorbootimage`, `superimage`... |
| `m checkbuild` | every module, with its checks |
| `m update-api` | accept a change of the API |
| `m dist`, `m sdk` | results of a release in `out/dist` |
| `m target-files-package otapackage` | input for signatures; complete OTA |
| `m otatools`, `m updatepackage` | tools as a zip; `PRODUCT-img.zip` |
| `m installclean` | empty the staging directories |
| `m clean` | remove `out/`: almost never necessary |
| `m -j8` | fewer jobs, when memory is short |
| `m soong_docs` | all module types: `out/soong/docs/` |

## Test the result

| Change | Meaning |
|---|---|
| application | `m APP`, `adb install` |
| native service | `m sync`, `adb sync`, `stop X; start X` |
| framework | `m framework-minus-apex services`, `adb sync`, restart it |
| `framework-res`, SELinux | `m framework-res` or `selinux_policy`, sync, reboot |
| APEX | `m APEX`, `adb install`, reboot |
| makefile, flag, kernel | `m`, `fastboot flashall` |

`adevice update` copies what differs, by content, and restarts what is needed. First: `adb root; adb remount`.

## Output

| Path | Meaning |
|---|---|
| `out/target/product/DEVICE/` | images, `$ANDROID_PRODUCT_OUT` |
| `.../system`, `vendor`, `product`... | staging: content of the partitions |
| `.../symbols/` | programs with symbols: **keep it with each image** |
| `out/soong/.intermediates/` | objects of each variant of each module |
| `out/host/linux-x86/bin/` | host tools |
| `out/error.log` | only the steps that failed |
| `out/verbose.log.gz` | all the commands |
| `out/soong.log`, `out/build.trace.gz` | phases, critical path; open in Perfetto |

## Why?

| Command | Meaning |
|---|---|
| `SOONG_NINJA=ninja NINJA_ARGS="-d explain" m X` | why each step runs |
| `siso query commands -C . out/...` | command of an output |
| `GENERATE_SOONG_DEBUG=true m nothing` | data for `soongdbg` |
| `soongdbg between APP LIB` | why is it in there; also `deps`, `star`, `query` |
| `SOONG_GEN_COMPDB=1 m nothing` | `compile_commands.json` for clangd |
| `SOONG_GEN_RUST_PROJECT=1 m nothing` | for rust-analyzer |

## Flags

| Command | Meaning |
|---|---|
| `build-flag get RELEASE_X` | value of a build flag; `trace`: where from |
| `printflags` | feature flags of the target |
| `overrideflags` | change feature flags in your tree |
| `aflags list`, `aflags enable PKG.FLAG` | on the device; only `READ_WRITE` can change |
| `PRODUCT_RELEASE_CONFIG_MAPS` | your own release configurations |

## Speed

| Variable | Meaning |
|---|---|
| `OUT_DIR=/fast/out` | another disk; one per branch |
| `USE_RBE=1` | remote execution, if you have a cluster |
| `USE_CCACHE=1`, `CCACHE_EXEC` | only useful if you delete `out/` often |
| `SOONG_ONLY=true` | no makefiles for modules: shorter analysis |
| `ANDROID_QUIET_BUILD=true` | fewer messages |
