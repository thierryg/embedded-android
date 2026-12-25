#!/bin/bash
# usage: conf.sh OUT DIR... : make policy.conf like Soong
out=$1; shift
order="flagging_macros security_classes initial_sids access_vectors global_macros neverallow_macros mls_macros mls_decl mls policy_capabilities te_macros ioctl_defines ioctl_macros nlmsg_defines nlmsg_macros TE roles_decl roles users initial_sid_contexts fs_use genfs_contexts port_contexts"
files=
for n in $order; do for d in "$@"; do
 if [ $n = TE ]; then [ -f $d/attributes ] && files+=" $d/attributes"; files+=" $(ls $d/*.te 2>/dev/null | LC_ALL=C sort | tr '\n' ' ')"; elif [ -f $d/$n ]; then files+=" $d/$n"; fi; done; done
flags=$(grep -rhoE 'is_flag_(en|dis)abled\([A-Z_a-z0-9]+' system/sepolicy/private system/sepolicy/public system/sepolicy/vendor | sed 's/.*(/-D target_flag_/; s/$/=true/' | sort -u)
m4 $flags --fatal-warnings -D mls_num_sens=1 -D mls_num_cats=1024 -D target_arch=x86_64 -D target_with_asan=false -D target_with_dexpreopt=true -D target_with_native_coverage=false -D target_build_variant=user -D is_cts=false -D target_full_treble=true -D target_compatible_property=true -D target_treble_sysprop_neverallow=true -D target_enforce_sysprop_owner=true -D target_exclude_build_test=false -D target_requires_insecure_execmem_for_swiftshader=false -D target_enforce_debugfs_restriction=true -D target_recovery=false -D target_restricts_ashmem_usage=true -D target_board_api_level=1000000 -s $files >$out
