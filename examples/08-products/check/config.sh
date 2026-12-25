#!/bin/bash
# config.sh - run the true product configuration of AOSP on the makefiles of ../aosp
#
# Usage: config.sh --fetch                      download what is missing into $AA_WORK (30 MB)
#        config.sh PRODUCT [VARIABLE...]        print variables, as "get_build_var" does
#        config.sh --makefiles PRODUCT          print the makefiles that PRODUCT inherits
#        VARIANT=user RELEASE=cp4a config.sh ...
#
# lunch runs ckati on build/make/core/config.mk. So does this script, in a tree that only
# contains makefiles. All the checks of the product and of the board are those of the build.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../../env.sh"
sources=$AA_WORK/aosp
tree=$AA_WORK/build/product-tree
tools=$AA_WORK/tools
branch=refs/heads/android17-qpr2-release
git=https://android.googlesource.com
BT_REV=e140418eb4753f83275e36ab4490d4724dea3e0e      # platform/prebuilts/build-tools

# Makefiles of other projects that the products inherit: "project path-in-project path-in-tree"
single_files="
platform/packages/modules/Virtualization build/apex/product_packages.mk packages/modules/Virtualization/apex/product_packages.mk
platform/frameworks/native build/phone-xhdpi-2048-dalvik-heap.mk frameworks/native/build/phone-xhdpi-2048-dalvik-heap.mk
platform/frameworks/av services/audiopolicy/audio_policy_config_vendor_1.mk frameworks/av/services/audiopolicy/audio_policy_config_vendor_1.mk
platform/hardware/interfaces audio/aidl/default/audio_effects.mk hardware/interfaces/audio/aidl/default/audio_effects.mk
toolchain/pgo-profiles sampling/afdo_profiles.mk toolchain/pgo-profiles/sampling/afdo_profiles.mk"

# Download one file of a git project: project, revision, path, destination
one_file() {
    [ -s "$4" ] && return
    mkdir -p "$(dirname "$4")"
    curl -fsSL "$git/$1/+/$2/$3?format=TEXT" | base64 -d > "$4.part"
    mv "$4.part" "$4"
}

# Download the makefiles, ckati, and compile release-config
fetch() {
    local project name path dest
    "$here/../../07-androidbp/check/run.sh" --fetch
    for project in build/make build/release device/google/cuttlefish device/generic/goldfish; do
        [ -d "$sources/$project" ] && continue
        name=$([ "${project%%/*}" = device ] && echo "$project" || echo "platform/$project")
        mkdir -p "$sources/$project.part"
        curl -fsSL "$git/$name/+archive/$branch.tar.gz" | tar -xz -C "$sources/$project.part"
        mv "$sources/$project.part" "$sources/$project"
    done
    while read -r name path dest; do
        [ -n "$name" ] && one_file "$name" "$branch" "$path" "$tree/$dest"
    done <<< "$single_files"
    for path in bin/ckati lib64/libjemalloc5.so lib64/libc++.so; do
        one_file platform/prebuilts/build-tools "$BT_REV" "linux-x86/$path" "$tools/kati/$path"
    done
    chmod +x "$tools/kati/bin/ckati"
    export GOROOT=$tools/go GOTOOLCHAIN=local GOPROXY=off GOFLAGS= GOPATH=$AA_WORK/build/go
    export GOCACHE=$AA_WORK/build/gocache GOWORK=$AA_WORK/build/soong.work
    "$here/../../07-androidbp/check/run.sh" > /dev/null           # writes $GOWORK
    mkdir -p "$tree/out"
    cd "$sources/build/soong"
    "$tools/go/bin/go" build -p 4 -o "$tree/out/release-config" ./cmd/release_config/release_config
}
if [ "${1:-}" = --fetch ]; then fetch; exit; fi
[ -x "$tree/out/release-config" ] && [ -x "$tools/kati/bin/ckati" ] || {
    echo "config.sh: the makefiles are missing, call: config.sh --fetch" >&2
    exit 2
}
list=
if [ "${1:-}" = --makefiles ]; then list=1; shift; fi
product=${1:?usage: config.sh PRODUCT [VARIABLE...]}
shift

# The tree: links to the projects, our device, and empty snapshots of old vendor libraries
cd "$tree"
mkdir -p build device out/tmp out/soong out/.module_paths
for d in make release soong blueprint; do ln -sfn "$sources/build/$d" "build/$d"; done
for d in google generic; do ln -sfn "$sources/device/$d" "device/$d"; done
ln -sfn "${OPAL_DEVICE:-$here/../aosp/device/example}" device/example
for v in 31 32 33 34; do
    mkdir -p "prebuilts/vndk/v$v/arm64"
    : > "prebuilts/vndk/v$v/arm64/Android.bp"
done

# What soong_ui prepares before it calls ckati
find -L device -maxdepth 4 -name AndroidProducts.mk | sort > out/.module_paths/AndroidProducts.mk.list
echo 1796000000 > out/build_date.txt
echo example > out/soong/build_number.txt
export TMPDIR=$tree/out/tmp OUT_DIR=out CALLED_FROM_SETUP=true BUILD_DATETIME_FILE=out/build_date.txt
export BUILD_NUMBER=example BUILD_USERNAME=builder BUILD_HOSTNAME=builder
export TARGET_PRODUCT=$product TARGET_BUILD_VARIANT=${VARIANT:-userdebug} DUMP_MANY_VARS="$*"
export LD_LIBRARY_PATH=$tools/kati/lib64
kati=("$tools/kati/bin/ckati" "TARGET_RELEASE=${RELEASE:-cp4a}" DUMPVARS_CONFIG_SUFFIX=)
if [ -z "$list" ]; then
    exec "${kati[@]}" -f build/make/core/config.mk dump-many-vars MAKECMDGOALS=droid
fi

# dumpconfig.mk writes everything that happens in 100 MB of CSV; keep the lines "inherit,A,B"
# and print them as a tree. A file that is inherited twice is only expanded once. In this
# release dumpconfig.mk stops after the products, at a check of board_config.mk: ignore it.
"${kati[@]}" -f build/make/core/dumpconfig.mk DUMPCONFIG_FILE=out/config.csv > out/config.log 2>&1 || true
grep -q "^inherit," out/config.csv || { tail -5 out/config.log >&2; exit 1; }
awk -F, '
    # Print one makefile and, below it, those that it inherits
    function show(file, depth,    i) {
        printf "%*s%s%s\n", 4 * depth, "", file, (file in seen) ? " (again)" : ""
        if (file in seen) return
        seen[file] = 1
        for (i = 1; i <= count[file]; i++) show(child[file, i], depth + 1)
    }
    $1 == "inherit" { if (!root) root = $2; child[$2, ++count[$2]] = $3 }
    END { show(root, 0) }' out/config.csv
rm out/config.csv
