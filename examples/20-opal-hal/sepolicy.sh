#!/bin/bash
# sepolicy.sh - compile the SELinux policy of the opal HAL with the policy of Android.
#
# Usage: sepolicy.sh [-q RULE]...
#
#   -q RULE   add one more rule to the domain of the HAL, to see what the build answers, e.g.
#             sepolicy.sh -q 'allow hal_opal_default system_data_file:file write;'
#
# The build of Android does the same: m4 expands the macros of all the files in a fixed order,
# and checkpolicy verifies the types, the permissions and the "neverallow" rules. Nothing goes
# to the device. The sources (30 MB) are fetched once, and checkpolicy is compiled from them.
set -eu
cd "$(dirname "$0")" && . ../env.sh
src=$AA_WORK/aosp build=$AA_WORK/build/sepolicy
opal=$PWD/aosp/vendor/example/opal/sepolicy
extra=
while getopts q: option; do [ "$option" = q ] && extra+="$OPTARG"$'\n' || exit 2; done

# fetch PROJECT REVISION DIRECTORY: one directory of a project of AOSP, if it is not there
fetch() {
    [ -n "$(ls -A "$src/$1/$3" 2>/dev/null)" ] && return
    mkdir -p "$src/$1/$3"
    curl -fsSL "https://android.googlesource.com/platform/$1/+archive/$2/$3.tar.gz" |
        tar -xz -C "$src/$1/$3"
}
for dir in public private vendor flagging; do fetch system/sepolicy 7e7e42e3ff01369c815bc4d4bd9d80e032f92d2b $dir; done
for dir in checkpolicy libsepol; do fetch external/selinux f43d51bda8d1d2e81b20af3d7cf0feb768d57d9f $dir; done

if [ ! -x "$build/checkpolicy/checkpolicy" ]; then
    mkdir -p "$build"
    cp -r "$src/external/selinux/checkpolicy" "$src/external/selinux/libsepol" "$build"
    make -s -C "$build/libsepol/src" libsepol.a CFLAGS="-O2 -w -I../include"
    make -s -C "$build/checkpolicy" checkpolicy CFLAGS="-O2 -w -I$build/libsepol/include" \
        LIBSEPOLA="$build/libsepol/src/libsepol.a"
fi

# [snippet:order]
# The order of system/sepolicy/build/soong/policy.go, with the .te files in the middle
dirs="$src/system/sepolicy/flagging $src/system/sepolicy/public $opal/public
      $src/system/sepolicy/private $opal/private $src/system/sepolicy/vendor $opal/vendor"
files=
for name in flagging_macros security_classes initial_sids access_vectors global_macros \
    neverallow_macros mls_macros mls_decl mls policy_capabilities te_macros ioctl_defines \
    ioctl_macros nlmsg_defines nlmsg_macros attributes '*.te' roles_decl roles users \
    initial_sid_contexts fs_use genfs_contexts port_contexts; do
    for dir in $dirs; do files+=" $(ls $dir/$name 2>/dev/null || true)"; done
done
# [/snippet]
printf '%s' "$extra" >"$build/extra.te"
files=${files/hal_opal_default.te/hal_opal_default.te $build/extra.te}

# The flags of the release are options of the build: all of them are on here
flags=$(cat $files | grep -oE 'is_flag_(en|dis)abled\([A-Za-z_0-9]+' | sort -u |
    sed 's/.*(/-D target_flag_/; s/$/=true/')
m4 --fatal-warnings $flags -D mls_num_sens=1 -D mls_num_cats=1024 -D target_arch=x86_64 \
    -D target_with_asan=false -D target_with_dexpreopt=true -D target_with_native_coverage=false \
    -D target_build_variant=user -D is_cts=false -D target_full_treble=true \
    -D target_compatible_property=true -D target_treble_sysprop_neverallow=true \
    -D target_enforce_sysprop_owner=true -D target_exclude_build_test=false \
    -D target_requires_insecure_execmem_for_swiftshader=false \
    -D target_enforce_debugfs_restriction=true -D target_recovery=false \
    -D target_restricts_ashmem_usage=true -D target_board_api_level=1000000 \
    -s $files >"$build/policy.conf"
if "$build/checkpolicy/checkpolicy" -M -c 30 -o "$build/policy" "$build/policy.conf" \
    >"$build/log" 2>&1; then
    echo "policy OK: $(grep -c '^ *allow ' "$build/policy.conf") allow rules," \
        "$(stat -c %s "$build/policy") bytes"
else
    sed "s|$src/||; s|$PWD/||" "$build/log" | head -20
    echo "policy REFUSED"
    exit 1
fi
