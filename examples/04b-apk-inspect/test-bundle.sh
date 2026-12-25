#!/bin/bash
# test-bundle.sh - install the splits of the App Bundle in stages: too few, enough, then a feature.
cd "$(dirname "$0")" && . ../lib.sh
P=org.example.sample
[ -d bin/splits ] || { ko "bin/splits is missing: call bundle.sh"; finish; }
expect "bundletool made one package per language and ABI" "^base-fr_3.apk base-master_3.apk base-x86_64_3.apk extra-master_3.apk " \
    "$(ls bin/splits | tr '\n' ' ')"
manifest() { ./apkmap.py xml "bin/splits/$1.apk" AndroidManifest.xml; }
expect "the base says which split it needs" 'requiredSplitTypes .* "base__abi"' "$(manifest base-master_3)"
expect "the split of the ABI says what it brings" 'splitTypes .* "base__abi"' "$(manifest base-x86_64_3)"

need_device
trap 'sh_user "pm uninstall $P; rm -f $T/aab-*.apk" >/dev/null 2>&1' EXIT
for file in bin/splits/*.apk; do push "$file" "aab-$(basename "$file")"; done
# [snippet:session]
# session OPTIONS SPLIT...: install several files as one package, in one transaction
session() {
    local id split options=$1
    id=$(sh_user "pm install-create $options" | grep -o '[0-9]*')
    shift
    for split in "$@"; do
        sh_user "pm install-write $id $split $T/aab-$split.apk" >/dev/null
    done
    sh_user "pm install-commit $id"
}
# [/snippet]
expect "the base alone is refused" "INSTALL_FAILED_MISSING_SPLIT" "$(session "" base-master_3)"
expect "with its ABI it is accepted" "Success" "$(session "" base-master_3 base-x86_64_3 base-fr_3)"
extra() { sh_user "am start -W -n $P/.extra.ExtraActivity"; }
expect "the activity of the feature does not exist" "does not exist" "$(extra)"
expect "the feature is added to the installed package" "Success" "$(session "-p $P" extra-master_3)"
sh_user "logcat -c"
expect "its activity starts" "Status: ok" "$(extra)"; sleep 1
expect "the split is on the class path of the application" "base.apk.*split_extra.apk" "$(sh_user "logcat -d -s extra:I")"
sh_user "pm path $P" | sed 's|.*/|    |'
finish
