# 04e-kotlin: what Kotlin becomes

The code of the chapter "Kotlin in Android". One program, in Kotlin and Java, started by
`app_process`; nothing is installed.

- `Constructs.kt`: one example of each construction. `show.sh` prints the class files.
- `Suspend.kt`: coroutines with the standard library only, and a dispatcher written on top of a Looper.
- `Structured.kt`: scopes, cancellation, Flow, with `kotlinx.coroutines` (downloaded from Maven Central
  by the Makefile, checked with its SHA-256).
- `Interop.kt`, `InteropUse.java`: each language calls the other one.
- `BenchJava.java`, `BenchKotlin.kt`, `bench.sh`: the same work in both languages, compiled by
  dex2oat, with the JIT compiler, and interpreted.
- `build.sh`: kotlinc, javac, D8, and R8, with the time and the size of each result.
- `compile-time.sh`: 300 classes in each language, to compare the compilers.

Run:

    make                               # about one minute; prints bin/build.txt
    make check                         # one pass of the benchmark; PASSES=9 for steady numbers
    ./show.sh ConstructsKt callers     # the bytecode of one function
    ./compile-time.sh 300 3

Expected result: `13 passed, 0 failed`. The times change with the load of the machine; the
allocations do not. Compare times only between lines of the same run, and keep the smallest of
several passes.
