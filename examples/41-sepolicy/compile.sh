#!/bin/bash
# compile.sh - add files of rules to the policy of the device, and check everything.
#
# Usage: compile.sh [-n] FILE.te...      -n   no check of the "neverallow" rules: 2 s, not 30 s
#
# Results in $AA_WORK/sepolicy/build: extra.cil, the new statements, and policy, which the kernel
# can load. The steps are those of Soong for a file of SYSTEM_EXT_PRIVATE_SEPOLICY_DIRS. The files
# of fetch.sh are necessary; checkpolicy and the sources come from ../20-opal-hal/sepolicy.sh.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
. "$here/../lib.sh"
check=1; [ "${1:-}" != -n ] || { check=0; shift; }
[ $# -gt 0 ] || { sed -n '2,/^set/s/^# \{0,1\}//p' "$0" >&2; exit 1; }
source=$AA_WORK/aosp/system/sepolicy device=$AA_WORK/sepolicy build=$AA_WORK/sepolicy/build
checkpolicy=$AA_WORK/build/sepolicy/checkpolicy/checkpolicy
export LC_ALL=C
[ -f "$device/order" ] || "$here/fetch.sh" >/dev/null
[ -x "$checkpolicy" ] || "$here/../20-opal-hal/sepolicy.sh" >/dev/null
[ -x "$device/bin/secilc" ] || {
    "$here/../44-ota/remote-zip.sh" get \
        "https://ci.android.com/builds/submitted/$CF_BUILD/$CF_TARGET/latest/raw/otatools.zip" \
        "$device" '^(bin/secilc|lib64/libc[+][+][.]so)$' >/dev/null
    chmod +x "$device/bin/secilc"
}
mkdir -p "$build"

# [snippet:conf]
# conf FILE.te...: the policy of the platform with more files, as one text in the language TE
conf() {
    local name directory files=() flag flags=()
    for name in flagging_macros security_classes initial_sids access_vectors global_macros \
        neverallow_macros mls_macros mls_decl mls policy_capabilities te_macros ioctl_defines \
        ioctl_macros nlmsg_defines nlmsg_macros '*.te' roles_decl roles users \
        initial_sid_contexts fs_use genfs_contexts port_contexts; do
        for directory in flagging public private; do
            [ "$name:$directory" = '*.te:flagging' ] || [ "$name" != '*.te' ] || files+=("$source/$directory/attributes")
            for file in "$source/$directory"/$name; do [ ! -f "$file" ] || files+=("$file"); done
        done
        [ "$name" != '*.te' ] || files+=("$@")
    done
    # These release flags are off in the build of the book; the others are on.
    for flag in $(cat "${files[@]}" | grep -oE 'is_flag_(en|dis)abled\([A-Za-z_0-9]+' | sed 's/.*(//' | sort -u); do
        case $flag in *MICROFUCHSIA | *UNLOCKED_STORAGE_API | *KEYRING_SEARCH) flag+=" false" ;; *) flag+=" true" ;; esac
        flags+=(-D "target_flag_${flag/ /=}")
    done
    m4 --fatal-warnings "${flags[@]}" -D mls_num_sens=1 -D mls_num_cats=1024 -D target_arch=x86_64 \
        -D target_with_asan=false -D target_with_dexpreopt=true -D target_with_native_coverage=false \
        -D target_build_variant=userdebug -D is_cts=false -D target_full_treble=true \
        -D target_compatible_property=true -D target_treble_sysprop_neverallow=true \
        -D target_enforce_sysprop_owner=true -D target_exclude_build_test=false \
        -D target_requires_insecure_execmem_for_swiftshader=true \
        -D target_enforce_debugfs_restriction=true -D target_recovery=false \
        -D target_restricts_ashmem_usage=false -D target_board_api_level=202604 -s "${files[@]}"
}
# [/snippet]

# [snippet:steps]
# 1. The platform alone, once; then the platform with the new files. 2. The difference.
[ -f "$build/plat.cil" ] || {
    conf > "$build/plat.conf"
    "$checkpolicy" -C -M -L -c 30 -o "$build/plat.cil" "$build/plat.conf"
}
conf "$@" > "$build/all.conf"
"$checkpolicy" -C -M -L -c 30 -o "$build/all.cil" "$build/all.conf" 2>&1 | sed "s|$PWD/||" >&2
awk '/^;;\* lm/ { origin = $2 == "lmx" ? $0 : ""; next }          # line and file of the next statement
    !/^\(/ { next }
    NR == FNR { known[$0]; next }
    !($0 in known) { if (origin) print origin; print; if (origin) print ";;* lme" }' \
    "$build/plat.cil" "$build/all.cil" | sed "s|$PWD/||" > "$build/extra.cil"
echo "extra.cil: $(grep -c '^(allow ' "$build/extra.cil") allow rules, $(grep -c '^(type ' "$build/extra.cil") types"

# 3. All the files of the device, in the order of init, with one more.
cd "$device"
options=(-m -M true -G -O -c 30 -f /dev/null)
[ $check = 1 ] || options+=(-N)
mapfile -t files < order
if ./bin/secilc "${options[@]}" -o "$build/policy" "${files[@]}" "$build/extra.cil" > "$build/log" 2>&1; then
    echo "policy: $(stat -c %s "$build/policy") bytes$([ $check = 1 ] && echo ', no neverallow violated')"
else
    # Two lines for each mistake: the rule, and the "neverallow" that forbids it, with its origin.
    awk '/neverallow check failed/ { origin = / from / ? $NF : "" }
        /^ *\(neverallow / { sub(/^ */, ""); never = substr($0, 1, 90) }
        /^ *\(allow / { sub(/^ */, ""); print; print "    " (origin ? origin ": " : "") never; failed = 1 }
        { line[NR] = $0 }
        END { if (!failed) for (i = 1; i <= NR && i <= 20; i++) print line[i] }' "$build/log"
    echo "policy REFUSED"; exit 1
fi
# [/snippet]
