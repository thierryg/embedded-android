#!/bin/bash
# zygotectl.sh - speak the protocol of the zygote socket (ZygoteConnection.java) by hand.
#
#   zygotectl.sh pid                      ask for the process number of the zygote
#   zygotectl.sh abi                      ask for the list of ABIs that it serves
#   zygotectl.sh fork [-u UID] [-n NAME] [-s SEINFO] CLASS [ARGUMENT...]
#                                         ask for a new process that runs CLASS.main()
#   zygotectl.sh -x COMMAND...            print the message in place of sending it
#
# Use it on a device that nobody else uses: a wrong message stops the zygote, and Android with it.
# Same options and same output as zygotectl.py. ADB gives the adb command (default: adb).
set -euo pipefail
SOCKET=/dev/socket/zygote

# Prints the message for a list of arguments: their number, then one per line.
encode() { printf '%s\n' "$#" "$@"; }

usage() { sed -n '2,/^set/{/^#/s/^# \{0,1\}//p}' "$0" >&2; exit 1; }

# Turns the options of the command line into arguments of ZygoteArguments.java.
fork_arguments() {
    local uid=99900 name=org.example.fork seinfo=default:targetSdkVersion=36
    while :; do
        case ${1:-} in
            -u) uid=$2 ;;
            -n) name=$2 ;;
            -s) seinfo=$2 ;;
            *) break ;;
        esac
        shift 2
    done
    [ $# -gt 0 ] || usage
    encode --runtime-args "--setuid=$uid" "--setgid=$uid" --runtime-flags=0 \
        --target-sdk-version=36 "--nice-name=$name" "--seinfo=$seinfo" "$@"
}

# escape: standard input as octal escapes for printf
escape() { od -An -v -to1 | tr -d '\n' | sed 's/ /\\/g'; }

# send MESSAGE [LEAVE]: sends the message, prints the answer in hexadecimal.
#
# After a fork, the zygote stays in a native loop that watches the newest connection only. If
# this client left now, the next request of system_server would wait for ever. A second request
# on the same connection, which is not a fork, brings the zygote back to its loop in Java. The
# pause is needed: the zygote reads one message at a time and drops the rest.
send() {
    local command
    command="printf '$(escape <<<"$1")'"
    if [ -n "${2:-}" ]; then
        command+="; sleep 0.5; printf '$(encode --get-pid | escape)'"
    fi
    ${ADB:-adb} shell "{ $command; } | su system timeout 3 nc -U $SOCKET | xxd -p" \
        </dev/null | tr -d '\r\n'
}

dry=
if [ "${1:-}" = -x ]; then dry=1; shift; fi
case ${1:-} in
    pid) message=$(encode --get-pid) ;;
    abi) message=$(encode --query-abi-list) ;;
    fork) message=$(fork_arguments "${@:2}") ;;
    *) usage ;;
esac
if [ -n "$dry" ]; then
    echo "$message"
    exit
fi
reply=$(send "$message" $([ "$1" != fork ] || echo leave))
if [ ${#reply} -lt 8 ]; then echo "no answer: is the peer allowed?" >&2; exit 1; fi
number=$((16#${reply:0:8}))
if [ "$1" = fork ]; then
    echo "pid $number wrapper $((16#${reply:8:2}))"
else # a string: its length, then its characters
    echo "$1 $(xxd -r -p <<<"${reply:8:number * 2}")"
fi
