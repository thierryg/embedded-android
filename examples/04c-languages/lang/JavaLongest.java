// JavaLongest.java: the reference version. Bytecode in classes2.dex, compiled by ART.
package org.example.polyglot;

/** The function of the example, in Java. */
public final class JavaLongest {
    private JavaLongest() {}

    // [snippet:java]
    /** Returns start * 1000 + steps for the longest Collatz chain that starts below limit. */
    public static long longest(int limit) {
        long best = 0, most = 0;
        for (long start = 1; start < limit; start++) {
            long n = start, steps = 0;
            while (n != 1) {
                n = n % 2 == 0 ? n / 2 : 3 * n + 1;
                steps++;
            }
            if (steps > most) {
                best = start;
                most = steps;
            }
        }
        return best * 1000 + most;
    }
    // [/snippet]
}
