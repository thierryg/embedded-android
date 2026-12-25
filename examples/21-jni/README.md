# 21-jni: the price and the rules of the border between Java and C

`Main.java` calls the same addition through an ordinary native method, a `@FastNative` one and a
`@CriticalNative` one, two million times each, and keeps the best round. `bench.cpp` registers
its functions with `RegisterNatives()` in `JNI_OnLoad()`, creates local and global references,
and raises an exception. `app_process` runs everything: no application is installed.

    make check

    native             18.8 ns
    @FastNative         4.5 ns
    @CriticalNative     1.8 ns

The library is loaded from the package without being extracted: it is stored without compression
and aligned on 16 KB pages (`System.load("/path/jnibench.apk!/lib/x86_64/libjnibench.so")`).
The figures are those of a virtual device; compare the ratios, not the values.
