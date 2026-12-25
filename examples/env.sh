# env.sh - versions and directories shared by the examples. Source it, do not run it.
#
# Everything large goes into $AA_WORK (default: ~/android-lab), never into the repository.
AA_WORK=${AA_WORK:-$HOME/android-lab}
# Build of Android used by the book: branch, target and number on https://ci.android.com
CF_BRANCH=aosp-android-latest-release
CF_TARGET=aosp_cf_x86_64_only_phone-userdebug
CF_BUILD=${CF_BUILD:-17174557}
# Container image (examples/Dockerfile) and container of the running virtual device
AA_IMAGE=${AA_IMAGE:-android-lab}
AA_CVD=${AA_CVD:-android-cvd}
export AA_WORK CF_BRANCH CF_TARGET CF_BUILD AA_IMAGE AA_CVD
