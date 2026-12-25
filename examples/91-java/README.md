# 91-java: Java and Kotlin for C programmers

The code of appendix B. `Primer.java` has one method for each surprise: signed bytes, references,
interfaces, lambdas, exceptions, containers, threads, reflection. `KotlinPrimer.kt` shows the same
ideas in Kotlin, in the same package.

    make            # bin/primer.apk: javac, kotlinc, then D8
    make check      # run it in Android

The package is not installed. `app_process` starts a runtime and calls `main()`:

    adb push bin/primer.apk /data/local/tmp/
    adb shell CLASSPATH=/data/local/tmp/primer.apk app_process /system/bin org.example.primer.Primer

Expected result: `11 passed, 0 failed`.
