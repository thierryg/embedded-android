/*
 * Main.java - measure the price of the border between Java and C, and show its rules.
 *
 * Run by app_process, so that no application is needed (see ../21-app-process).
 */
package org.example.jnibench;

import dalvik.annotation.optimization.CriticalNative;
import dalvik.annotation.optimization.FastNative;

/** Three native methods that add two numbers, and the measurement. */
public class Main {
    // [snippet:natives]
    static native int addNormal(int a, int b);

    /** No transition to the state Native: the garbage collector must wait for the end of the call. */
    @FastNative
    static native int addFast(int a, int b);

    /** The same, and neither JNIEnv nor class: primitive types only, static methods only. */
    @CriticalNative
    static native int addCritical(int a, int b);
    // [/snippet]

    static native int makeStrings(int n, boolean keep);

    static native int keepGlobal(Object object);

    static native void fail(String message);

    /** The body to measure. */
    interface Loop {
        int run(int n);
    }

    /** Print the best time of a call in 12 rounds: the first ones also pay for the compilation. */
    private static double measure(String name, Loop loop) {
        final int n = 2_000_000;
        long best = Long.MAX_VALUE;
        for (int round = 0; round < 12; round++) {
            long start = System.nanoTime();
            loop.run(n);
            best = Math.min(best, System.nanoTime() - start);
        }
        System.out.printf("%-16s %6.1f ns%n", name, (double) best / n);
        return (double) best / n;
    }

    /** Entry point. The argument is the package that contains the library. */
    public static void main(String[] args) {
        System.load(args[0] + "!/lib/x86_64/libjnibench.so");
        measure("empty loop", n -> { int s = 0; for (int i = 0; i < n; i++) s += i; return s; });
        measure("native", n -> { int s = 0; for (int i = 0; i < n; i++) s = addNormal(s, i); return s; });
        measure("@FastNative", n -> { int s = 0; for (int i = 0; i < n; i++) s = addFast(s, i); return s; });
        measure("@CriticalNative", n -> { int s = 0; for (int i = 0; i < n; i++) s = addCritical(s, i); return s; });

        System.out.println("local references, given back: " + makeStrings(100_000, false));
        System.out.println("local references, kept: " + makeStrings(100_000, true));
        System.out.println("kind of the kept reference: " + keepGlobal(new Object()) + " (2 is JNIGlobalRefType)");
        try {
            fail("thrown by C");
        } catch (IllegalStateException e) {
            System.out.println("caught: " + e.getMessage());
        }
        System.exit(0);
    }
}
