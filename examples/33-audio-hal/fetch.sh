#!/bin/bash
# fetch.sh - get the AIDL files of the audio HAL from AOSP and generate the C++ stubs.
#
# Usage: fetch.sh DIRECTORY
# The revisions are those of the build that runs in ../cuttlefish.
set -euo pipefail
. "$(cd "$(dirname "$0")" && pwd)/../env.sh"
dir=$1
git=https://android.googlesource.com/platform
HAL_REV=ad6c3f901a7d9bcd7129c59c6b2bd59348c8e356       # platform/hardware/interfaces
MEDIA_REV=da4a658dbc88e0642f59bcdf831bd16ddc29bcca     # platform/system/hardware/interfaces
NATIVE_REV=593e3052380a5890d9c5fcefcda1e7275f6a2c01    # platform/frameworks/native

# get REPOSITORY REVISION PATH TARGET: extract the directory android/ of PATH in TARGET
get() { curl -fsSL "$git/$1/+archive/$2/$3.tar.gz" | tar -xz -C "$dir/$4" android; }

mkdir -p "$dir/aidl" "$dir/gen/include"
get hardware/interfaces $HAL_REV audio/aidl aidl
get hardware/interfaces $HAL_REV common/aidl aidl
get hardware/interfaces $HAL_REV common/fmq/aidl aidl
get system/hardware/interfaces $MEDIA_REV media/aidl aidl
get frameworks/native $NATIVE_REV libs/binder/ndk/include_cpp gen/include
cd "$dir/aidl"
find android/hardware android/media/audio -name '*.aidl' > ../files
"$AA_WORK/tools/bin/aidl" --lang=ndk --structured --stability=vintf --min_sdk_version=35 \
    -I . -o "$dir/gen" -h "$dir/gen/include" $(cat ../files)
# The compiler is more recent than the headers of this build: drop the arguments that they ignore.
grep -rl 'onTransact, nullptr, nullptr,0)' "$dir/gen" | xargs sed -i 's/onTransact, nullptr, nullptr,0)/onTransact)/'
touch "$dir/done"
