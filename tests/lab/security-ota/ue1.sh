#!/bin/bash
# ue1.sh - extracts of update_engine for the chapter on updates
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp/system/update_engine
echo "== states"; sed -n '/enum class UpdateStatus/,/^};/p' client_library/include/update_engine/update_status.h
echo "== errors"; sed -n '/enum class ErrorCode/,/^};/p' common/error_code.h | grep -E ' = ' | tr -s ' \n' ' '; echo
echo "== aidl"; find . -name '*.aidl' | head -20; grep -vE '^ *(\*|/\*|//)' binder_bindings/android/os/IUpdateEngine.aidl | grep -v '^$'
echo "== actions"; sed -n '/void UpdateAttempterAndroid::BuildUpdateActions/,/^}/p' aosp/update_attempter_android.cc
echo "== init"; ls init aosp/../*.rc 2>/dev/null; cat init/update-engine.rc
echo "== flags"; aws=$(find flags -type f | head); echo $aws; cat flags/*.aconfig | grep -E 'name:|description' 
