#!/bin/bash
# test.sh - run the HAL and its VTS tests on a running device, without changing its partitions.
#
# A private servicemanager reads a private copy of the VINTF directories: the declaration of the
# HAL is a bind mount that only our processes see.
cd "$(dirname "$0")" && . ../lib.sh
api=aosp/vendor/example/opal/hal/aidl/aidl_api/org.example.hardware.opal
expect "version 2 is compatible with version 1" "^0$" \
    "$("$AA_WORK/tools/bin/aidl" --checkapi=compatible $api/1 $api/current; echo $?)"
need_device
for file in bin/* in-world.sh aosp/vendor/example/opal/vintf/*.xml; do push "$file" "c20-$(basename "$file")"; done
sh_root "mkdir -p $T/opal && cd $T && for file in c20-*; do mv \$file opal/\${file#c20-}; done"

# [snippet:world]
out=$(sh_root "cd $T/opal || exit 1
    mkdir -p vendor system_ext
    cp /vendor/etc/vintf/manifest/* opal-default.xml vendor/
    cp -r /system_ext/etc/vintf/* system_ext/
    cp framework_matrix.xml system_ext/compatibility_matrix.opal.xml
    ./world -s ./opal-service-v2 temperature 2>&1
    ./world -s -b $T/opal/vendor:/vendor/etc/vintf/manifest \
               -b $T/opal/system_ext:/system_ext/etc/vintf sh ./in-world.sh $T/opal")
# [/snippet]
echo "$out"
expect "without a manifest, addService() fails" "IOpal/default: addService: exception -3" "$out"
expect "version 1 passes the tests, one is skipped" "this HAL has the version 1" "$out"
expect "version 2 passes the 5 tests" "^\[  PASSED  \] 5 tests" "$out"
expect "dumpsys reaches the HAL" "^opal: mode OFF, [0-9]+ measurements" "$out"
expect "the manifest and the matrix match" "DM +FCM +org.example.hardware.opal.IOpal/default \(@2\)" "$out"

out=$(sh_root "$T/opal/passthrough")
echo "$out"
expect "the mapper HAL is a library" "^mapper/.*: loaded in this process" "$out"
out=$(./hals.sh light)
echo "$out"
expect "hals.sh finds the process of a HAL" "^/.*light.*\(pid [0-9]+" "$out"
expect "the system does not know the service" "^$" "$(sh_root "service list | grep example.hardware.opal")"
sh_root "rm -r $T/opal"
finish
