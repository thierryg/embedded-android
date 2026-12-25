#!/bin/bash
# daemons.sh - the services of init that run on the device: user, domain, sockets, .rc file.
#
# Usage: daemons.sh [-a] [PATTERN]
#
#   -a         also list the services that do not run
#   PATTERN    only the lines that match (grep -E), for example: daemons.sh '^(logd|vold) '
#
# init publishes the state of each service in the property init.svc.NAME, and its pid in
# init.svc_debug_pid.NAME. The rest is in the .rc files of the partitions and of the APEXes.
set -u
cd "$(dirname "$0")"
all=0
[ "${1:-}" = -a ] && all=1 && shift
pattern=${1:-.}

../cuttlefish/cvd.sh sh '
getprop | sed -n "s/^\[init\.svc_debug_pid\.\(.*\)\]: \[\(.*\)\]/pid \1 \2/p"
ps -A -o PID,USER,LABEL | sed "s/^ */ps /"
for file in /system/etc/init/hw/*.rc /system/etc/init/*.rc /system_ext/etc/init/*.rc \
    /product/etc/init/*.rc /vendor/etc/init/hw/*.rc /vendor/etc/init/*.rc /apex/*/etc/*.rc; do
    [ -f $file ] || continue
    # There is one file for each kind of zygote: init.rc imports only one of them
    case $file in *init.zygote*) [ $file = /system/etc/init/hw/init.$(getprop ro.zygote).rc ] || continue;; esac
    echo "file $file"
    grep -E "^(service|on|import)|^ +(class|socket|disabled|oneshot|interface) |^ +(disabled|oneshot)$" $file
done' </dev/null | awk -v all=$all '
    # Print the service that we have read
    function flush() {
        if (name != "" && !(name in done) && (all || (name in pid))) {
            p = (name in pid) ? pid[name] : "-"
            printf "%s %s %s %s %s %s %s\n", name, p, (p in user) ? user[p] : "-",
                (p in domain) ? domain[p] : "-", class, (sockets != "") ? sockets : "-", file
            done[name] = 1
        }
        name = ""
    }
    $1 == "pid" && NF == 3 { pid[$2] = $3; next }
    $1 == "ps" { split($4, label, ":"); user[$2] = $3; domain[$2] = label[3]; next }
    $1 == "file" { flush(); file = $2; next }
    $1 == "service" { flush(); name = $2; class = "default"; sockets = ""; next }
    $1 == "on" || $1 == "import" { flush(); next }
    $1 == "class" { class = $2; next }
    $1 == "socket" { sockets = sockets (sockets == "" ? "" : ",") $2 }
    END { flush() }' | sort -t ' ' -k2,2n | grep -E "$pattern" |
    awk 'BEGIN { print "SERVICE PID USER DOMAIN CLASS SOCKETS FILE" } { print }' | column -t
