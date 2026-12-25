#!/bin/bash
# fetch.sh - take from the archives of the build only the members that the tests need
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
: "${REPO:?}" "${AA_WORK:?}"
set -e
S=${AA_WORK%/*}
B=https://ci.android.com/builds/submitted/17174557/aosp_cf_x86_64_only_phone-userdebug/latest/raw
z() { python3 -I $S/w/g44/tool/rzip.py "$@"; }
df -h $S | tail -1
z $B/otatools.zip get $S/w/g44/otatools '^(bin/(delta_generator|ota_from_target_files|ota_extractor|lpunpack|avbtool|mkfs.erofs|fsck.erofs|apexer|deapexer|apexd_host|sign_apex|signapk|sefcontext_compile|check_ota_package_signature|update_host_simulator|zucchini|bsdiff|fec|care_map_generator|brotli|soong_zip|zip2zip|zipalign|aapt2|apksigner|sign_target_files_apks|e2fsdroid|mke2fs|lpmake|checkvintf)$|lib64/|framework/|build/make/target/product/security/|external/avb/test/data/testkey_rsa(2048|4096).pem)'
z $B/aosp_cf_x86_64_only_phone-target_files-17174557.zip get $S/w/g44/tf '^(META/|IMAGES/(system_dlkm|odm|odm_dlkm|vendor_dlkm|vbmeta|vbmeta_system_dlkm|vbmeta_system|vbmeta_vendor_dlkm)\.(img|map)$|OTA/|[A-Z_]+/(etc/)?build\.prop$|[A-Z_]+/etc/vintf/|ROOT/)' 
z $B/aosp_cf_x86_64_only_phone-ota-17174557.zip get $S/w/g44/ota '(metadata|metadata.pb|apex_info.pb|care_map.pb|payload_properties.txt|otacert)$'
z $B/aosp_cf_x86_64_only_phone-ota-17174557.zip off .
chmod +x $S/w/g44/otatools/bin/*; du -sh $S/w/g44/*; df -h $S | tail -1
