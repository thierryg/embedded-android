#!/bin/bash
# test.sh - run the same probe in five sandboxes and compare what each one refuses.
#
# Usage: test.sh            the checks
#        test.sh --table    also print the five reports side by side
cd "$(dirname "$0")" && . ../lib.sh
need_device
package=org.example.sandbox
push bin/sandbox
sh_user "logcat -c -b main" >/dev/null 2>&1
install_apk bin/sandbox-app.apk >/dev/null
sh_user "am start -W -n $package/.MainActivity" >/dev/null
for _ in $(seq 30); do
    log=$(sh_user "logcat -d -v raw -s sandbox:I")
    [ "$(grep -c '| end$' <<<"$log")" -ge 2 ] && break
    sleep 0.5
done
root=$(sh_root "$T/sandbox")
shell=$(sh_user "$T/sandbox")
runas=$(sh_user "run-as $package sh -c 'cp $T/sandbox . && ./sandbox .; rm -f sandbox'")
app=$(sed -n 's/^app| //p' <<<"$log" | grep -v '^end$')
isolated=$(sed -n 's/^isolated| //p' <<<"$log" | grep -v '^end$')
sh_user "pm uninstall $package; rm -f $T/sandbox $T/sandbox-app.apk" >/dev/null

# value REPORT NAME: one value of a report (the names take 32 columns)
value() { grep -F -- "$2" <<<"$1" | head -1 | cut -c34-; }

if [ "${1:-}" = --table ]; then
    while read -r line; do
        name=$(cut -c1-32 <<<"$line" | sed 's/ *$//')
        printf '%s\n' "$name"
        for kind in root shell runas app isolated; do printf '    %-9s %s\n' $kind "$(value "${!kind}" "$name")"; done
    done <<<"$shell"
fi
expect "root of a userdebug build is not confined" "u:r:su:s0" "$(value "$root" "SELinux context")"
expect "shell: user 2000" "^2000 / 2000" "$(value "$shell" "uid / gid")"
expect "app: a UID of the range 10000 to 19999" "^1[0-9]{4} / 1[0-9]{4}" "$(value "$app" "uid / gid")"
expect "app: domain untrusted_app, with categories" "u:r:untrusted_app.*:s0:c[0-9]+" "$(value "$app" "SELinux context")"
expect "app: no capability, even in the bounding set" "^0000000000000000" "$(value "$app" "bounding capabilities")"
expect "app: a seccomp filter" "^2" "$(value "$app" "seccomp mode")"
expect "app: chroot() is refused by seccomp" "SIGSYS" "$(value "$app" "chroot()")"
expect "shell: chroot() is refused by the kernel" "not permitted" "$(value "$shell" "chroot()")"
expect "app: no Internet socket without the permission" "not permitted" "$(value "$app" "socket(AF_INET) ")"
expect "shell: Internet socket (group inet)" "allowed" "$(value "$shell" "socket(AF_INET) ")"
expect "app: cannot execute a file that it has written" "Permission denied" "$(value "$app" "exec a file")"
expect "isolated: a UID of the range 90000 to 99999" "^9[0-9]{4} / 9[0-9]{4}" "$(value "$isolated" "uid / gid")"
expect "isolated: domain isolated_app" "u:r:isolated_app" "$(value "$isolated" "SELinux context")"
expect "isolated: cannot write in the directory of the application" "cannot write" "$(value "$isolated" "exec a file")"
expect "the probe leaves init running" "S" "$(sh_root "sed -n 's/^State:.//p' /proc/1/status")"
expect "the probe leaves no mount" "^0" "$(sh_root "grep -c ' /mnt ro' /proc/1/mountinfo")"
expect "run-as: the UID of the application, without seccomp" "^0" "$(value "$runas" "seccomp mode")"
finish
