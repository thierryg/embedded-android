#!/bin/bash
# r.sh - run a JNI benchmark with app_process under CheckJNI, with and without JIT
. ../lib.sh
T=/data/local/tmp
sh_user "logcat -c; CLASSPATH=$T/jnibench.apk app_process -Xcheck:jni /system/bin org.example.jnibench.Main $T/jnibench.apk; echo; echo NOJIT; CLASSPATH=$T/jnibench.apk app_process -Xusejit:false /system/bin org.example.jnibench.Main $T/jnibench.apk; logcat -d | grep -E 'app_process|DEBUG|abort' | cut -c1-200| head -20; ls -la /data/local/tmp"
