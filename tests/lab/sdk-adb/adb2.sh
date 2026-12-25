#!/bin/bash
# adb2.sh - test adb shell traps (stdin, quoting, exit status, line endings), push, pull and forwarding
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; export AA_WORK=$S/w; P=$REPO; C=$P/examples/cuttlefish/cvd.sh
D=$S/w/cvd; mkdir -p $D/I; cd $D/I
x() { timeout 60 docker exec -i -u $(id -u) -e HOME=$D -w $D/I android-cvd "$@"; }
A="../bin/adb -s 127.0.0.1:6520"
s() { echo "\$ $*"; }
echo "--- stdin trap"
printf 'one\ntwo\nthree\n' > list; x bash -c "while read n; do $A shell echo got \$n; done < list"
echo "--- with -n"; x bash -c "while read n; do $A shell -n echo got \$n; done < list"
echo "--- quoting"
x $A shell echo 'a   b' ; x $A shell "echo 'a   b'"; x $A shell 'echo $HOSTNAME; for i in 1 2; do echo $i; done'
x bash -c "$A shell ls '/data/local/tmp/*.nothing'"; echo "status $?"
echo "--- pipe status"; x $A shell 'false | true'; echo $?; x $A shell 'set -o pipefail; false | true'; echo $?
echo "--- cr lf"; x $A shell -tt 'echo a' | xxd | head -2; x $A shell 'echo a' | xxd
echo "--- exec-out vs shell binary"; x $A exec-out 'head -c 5000 /dev/urandom' | wc -c; x $A shell 'printf "\r\n\0x"' | xxd
echo "--- exec-out status"; x $A exec-out 'exit 5'; echo "status $?"
echo "--- exec-in"; echo hello | x $A exec-in 'cat > /data/local/tmp/I-in'; sleep 1;  x $A shell cat /data/local/tmp/I-in
echo "--- shell with stdin"; echo hello2 | x $A shell 'cat > /data/local/tmp/I-in; wc -c < /data/local/tmp/I-in'
echo "--- push/pull"; head -c 3000000 /dev/zero > zeros; mkdir -p d/e; echo 1 > d/e/f; echo x > d/g
x $A push -n zeros /data/local/tmp/; x $A push zeros /data/local/tmp/I-z; x $A push -Z zeros /data/local/tmp/I-z; x $A push -z lz4 zeros /data/local/tmp/I-z
x $A push d /data/local/tmp/I-d; x $A push --sync d /data/local/tmp/I-d; x $A shell find /data/local/tmp/I-d; x $A push --sync d /data/local/tmp/I-d
x $A pull /data/local/tmp/I-d ./pulled; x $A pull -a /data/local/tmp/I-z zz; ls -la --time-style=full-iso zz; x $A shell ls -l /data/local/tmp/I-z
x $A push zeros /system/etc/x; echo "status $?"; x $A pull /nosuch .; echo "status $?"; x $A pull /data/system/packages.xml; echo "status $?"; x $A ls /data/local/tmp | head
echo "--- forward"; x $A forward tcp:0 localabstract:opal; x $A forward tcp:6100 tcp:7100; x $A forward --no-rebind tcp:6100 tcp:7101; echo "st $?"; x $A forward --list; x $A forward --remove tcp:6100; x $A forward --list
x $A reverse tcp:8000 tcp:8001;  x $A reverse --list; x $A shell 'ss -ltn 2>/dev/null | head; netstat -ltn | grep 8000'; x $A reverse --remove tcp:8000; x $A reverse --list
x $A forward --list | awk '{print $2}' | while read f; do x $A forward --remove $f </dev/null; done; x $A forward --list
x $A shell rm -rf /data/local/tmp/I-in /data/local/tmp/I-z /data/local/tmp/I-d; x $A shell ls -la /data/local/tmp
cd $D; rm -r $D/I
