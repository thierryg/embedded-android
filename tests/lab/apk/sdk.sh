#!/bin/bash
# sdk.sh - install an SDK library and its application, then list libraries and query their loaders
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $REPO/examples/04b-shared-library; . ../lib.sh; need_device; . ./report.sh; W=$AA_WORK/K/sdk
install_apk $W/sdkapp.apk | cut -c1-250; install_apk $W/sdklib.apk;  sh_user "pm list libraries -v | grep greeting; dumpsys package libraries | grep greeting; pm list packages | grep greeting"
install_apk $W/sdkapp.apk | cut -c1-250; sh_user "content call --uri content://org.example.greeting.app.sdk --method direct" | cut -c1-300;sh_user "content call --uri content://org.example.greeting.app.sdk --method loaders" | cut -c1-600
sh_user "pm uninstall org.example.greeting.sdklib"; sh_user "pm uninstall org.example.greeting.app.sdk";  sh_user "pm uninstall org.example.greeting.sdklib"; sh_user "pm list packages | grep greeting"
