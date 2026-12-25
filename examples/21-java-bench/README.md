# 21-java-bench - the same loops, interpreted, compiled and in C++

`Main.java` and `cbench.cpp` contain the same five loops: arithmetic, arrays, floating point,
virtual calls and allocation. `bench.sh` runs them on the device in six ways: C++, code
compiled by `dex2oat` with and without the JIT compiler, JIT compiler alone, the interpreter
`nterp`, and the interpreter in C++ that debugging uses.

`make check` prints the medians in microseconds and checks two orders that do not depend on
the machine. `PASSES=9 make check` repeats everything nine times.

The test then installs the same package twice, with `install-dm.sh` and with `pm install`. In
the first case a `.dm` file goes with the APK: it contains a baseline profile, made from
`profile.txt`, and the methods that it names are compiled at once (`status=speed-profile`,
`reason=install-dm`). The second one is only verified.

These loops are very small. They show the cost of each way to execute code, not the speed of
an application, where most of the time is spent in the framework, in the kernel and in waiting.
