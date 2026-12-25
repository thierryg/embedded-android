#!/bin/bash
# try.sh OUT.cil EXTRA.te... : the platform policy, as Soong builds it
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
export LC_ALL=C
S=$LAB; sp=$S/w/aosp/system/sepolicy; out=$1; shift
order="flagging_macros security_classes initial_sids access_vectors global_macros neverallow_macros mls_macros mls_decl mls policy_capabilities te_macros ioctl_defines ioctl_macros nlmsg_defines nlmsg_macros TE roles_decl roles users initial_sid_contexts fs_use genfs_contexts port_contexts"
files=()
for o in $order; do
  if [ $o = TE ]; then for d in public private; do for f in $sp/$d/attributes $sp/$d/*.te; do [ -f "$f" ] && files+=("$f"); done; done; files+=("$@")
  elif [ $o = flagging_macros ]; then files+=($sp/flagging/flagging_macros)
  else for d in public private; do [ -f $sp/$d/$o ] && files+=($sp/$d/$o); done; fi
done
RELEASE_AVF_ENABLE_MICROFUCHSIA=false RELEASE_UNLOCKED_STORAGE_API=false RELEASE_SEPOLICY_RESTRICT_KERNEL_KEYRING_SEARCH=false
flags=(); for f in $(grep -rhoE "RELEASE_[A-Z_]*" $sp/flagging/Android.bp | sort -u); do v=${!f:-true}; flags+=(-D target_flag_$f=$v); done
nl=$S/w/g44/sep/newline; echo > $nl; list=(); for f in "${files[@]}"; do list+=("$f" $nl); done
cd $S/w/aosp
m4 --fatal-warnings -D mls_num_sens=1 -D mls_num_cats=1024 -D target_arch=x86_64 -D target_with_asan=false -D target_with_dexpreopt=true -D target_with_native_coverage=false -D target_build_variant=userdebug -D is_cts=false -D target_full_treble=true -D target_compatible_property=true -D target_treble_sysprop_neverallow=true -D target_enforce_sysprop_owner=true -D target_exclude_build_test=false -D target_requires_insecure_execmem_for_swiftshader=true -D target_enforce_debugfs_restriction=true -D target_recovery=false -D target_restricts_ashmem_usage=false -D target_board_api_level=202604 "${flags[@]}" -s $(printf '%s\n' "${list[@]}" | sed "s|^$S/w/aosp/||") > $out.conf || exit 1
sed -i -E "/^policycap (functionfs_seclabel|memfd_class|bpf_token_perms|genfs_seclabel_wildcard)/d" $out.conf
$REPO/examples/container.sh checkpolicy -C -M -c 30 -o $out $out.conf
