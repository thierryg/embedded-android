#!/system/bin/sh
# 21b-jit-threshold.sh - device, shell: first round with the default JIT threshold and with 1000
cd /data/local/tmp; for i in 1 2 3 4 5; do for t in default 1000; do o=-Xusejit:true; [ $t = 1000 ] && o=-Xjitthreshold:1000; dalvikvm64 -Xusejit:true $o -cp $PWD/jbx.apk org.example.bench.Main 25 | sed "s/^/$t /"; done; done; rm jbx.apk; rm -rf /data/local/tmp/oat/x86_64/jbx.odex
