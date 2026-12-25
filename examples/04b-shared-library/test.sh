#!/bin/bash
# test.sh - use one library in the ways that need no change of the system: in the package, as a
# package of its own, through a service, as a file. The way that changes the system is in
# test-system.sh, which needs the second virtual device; "make check" runs both.
cd "$(dirname "$0")" && . ../lib.sh
. ./report.sh
need_device
clean() {
    local p
    for p in jar aar uses optional fallback static service dynamic; do sh_user "pm uninstall $APP.$p"; done
    sh_user "pm uninstall org.example.greeting.service"
    for p in 1 2; do sh_user "pm uninstall --versionCode $p org.example.greeting.ui"; done
    sh_user "rm -f $T/app-*.apk $T/greeting-*.apk"
}
clean >/dev/null 2>&1
trap 'clean >/dev/null 2>&1' EXIT

title "1. copied into the package: a JAR, then an AAR"
install jar && report jar direct
expect "the class comes from the package" "PathClassLoader.*app.jar-.*base.apk" "$out"
expect "in the loader of the application" " same loader" "$out"
install aar && report aar ui
expect "the resource of the AAR has a number of the application" "resource 0x7f01" "$out"
expect "its native code is loaded" "pages of [0-9]+ bytes" "$out"

title "2. a library that the system does not have"
install uses; expect "required: the installation is refused" "MISSING_SHARED_LIBRARY" "$out"
install optional; expect "optional: the installation succeeds" "Success" "$out"
report optional direct
expect "but the class is missing at run time" "NoClassDefFoundError" "$out"

title "3. a package of its own: <static-library>"
install static; expect "refused without the library" "MISSING_SHARED_LIBRARY" "$out"
for v in 1 2; do install_library $v; expect "version $v is installed" "Success" "$out"; done
out=$(sh_user "dumpsys package libraries" | grep "org.example.greeting"); echo "$out"
expect "both versions are present" "version=2" "$(grep version=1 <<<"$out" >/dev/null && echo "$out")"
install static; expect "the application is accepted" "Success" "$out"
report static direct
expect "the class comes from the other package" "greeting.ui_1-.*base.apk" "$out"
expect "in a class loader of its own" "NOT the loader" "$out"
expect "version 2 does not replace the version requested" "runs version 1" "$out"
report static ui
expect "the resources of the library got a package number" "resource 0x02010000" "$out"
expect "its native code is loaded from the other package" "pages of [0-9]+ bytes" "$out"
expect "a library that is used cannot be removed" "DELETE_FAILED_USED_SHARED_LIBRARY" \
    "$(sh_user "pm uninstall --versionCode 1 org.example.greeting.ui")"

title "4. a service with an AIDL interface"
install service; report service remote
expect "without the service: an error to handle" "not installed" "$out"
install_file greeting-service-1.apk; report service remote
expect "the code runs in another process" "of org.example.greeting.service" "$out"
report service direct; expect "the client does not contain the class" "NoClassDefFoundError" "$out"
install_file greeting-service-2.apk; report service remote
expect "an update of the service changes all its clients" "runs version 2" "$out"
expect "and the client had to bind again" "connected disconnected died connected" "$out"

title "5. a file that the application loads: DexClassLoader"
install dynamic; report dynamic dynamic writable
expect "a writable DEX file is refused" "SecurityException: Writable dex file" "$out"
report dynamic dynamic
expect "a read-only file is accepted" "DexClassLoader.*code_cache/greeting.jar" "$out"
expect "a writable native library is refused" "^writable .so: refused" "$out"
finish || exit 1
[ "${1:-}" = --first ] || ./test-system.sh
