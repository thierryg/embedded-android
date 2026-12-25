/*
 * Bench.java - the clock and the counter of allocations, common to both halves.
 */
package org.example.kt;

import android.os.Debug;
import java.util.Arrays;
import java.util.function.LongSupplier;

public class Bench {
    private static long sink;           // the results go here, so that no call can be removed

    /** Bytes allocated by the process since its start. */
    private static long allocated() {
        return Long.parseLong(Debug.getRuntimeStat("art.gc.bytes-allocated"));
    }

    /** Run "work" for a while to let the JIT compile, then print the median of 15 measures. */
    static void run(String language, String name, LongSupplier work) {
        long until = System.nanoTime() + 250_000_000L;
        int count = 0;
        while (System.nanoTime() < until) {
            sink += work.getAsLong();
            count++;
        }
        int repeat = Math.max(1, count / 20);       // about 12 ms for each measure
        long[] ns = new long[15];
        long before = allocated();
        for (int i = 0; i < ns.length; i++) {
            long start = System.nanoTime();
            for (int r = 0; r < repeat; r++) {
                sink += work.getAsLong();
            }
            ns[i] = (System.nanoTime() - start) / repeat;
        }
        long bytes = (allocated() - before) / (15L * repeat);
        Arrays.sort(ns);
        System.out.println(language + " " + name + " " + ns[ns.length / 2] + " " + bytes);
    }
}
