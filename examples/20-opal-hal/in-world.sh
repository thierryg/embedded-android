#!/system/bin/sh
# in-world.sh - executed on the device by test.sh, in the private Binder world of ../18-raw-binder.
#
# Usage: in-world.sh DIRECTORY       (the directory that contains the programs)
cd "$1" || exit 1
echo 23500 >temperature
for version in 1 2; do
    echo "== service compiled with version $version of the interface"
    ./opal-service-v$version "$PWD/temperature" &
    sleep 0.4
    ./VtsHalOpalTargetTest --gtest_brief=1 | tail -n +2
    dumpsys org.example.hardware.opal.IOpal/default
    kill $!
    sleep 0.3
done
echo "== the device manifest (DM) and the framework matrix (FCM)"
vintf | grep opal
vintf | grep checkCompatibility
