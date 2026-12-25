#!/bin/bash
# find5.sh - print the source sections that implement process groups, task profiles and freezing
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
sed -n 809,1000p system/core/libprocessgroup/processgroup.cpp
sed -n 140,205p system/core/libprocessgroup/task_profiles.cpp
sed -n 725,770p system/core/init/service.cpp
sed -n 560,580p system/core/init/service.cpp
sed -n 333,384p frameworks/base/core/jni/android_util_Process.cpp
sed -n 2907,2985p frameworks/base/services/core/java/com/android/server/am/CachedAppOptimizer.java
