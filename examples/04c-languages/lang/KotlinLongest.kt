// KotlinLongest.kt: the same in Kotlin, with a sequence, a lambda, and a Pair, so that the
// standard library is really used. R8 keeps only the classes that are reached.
package org.example.polyglot

object KotlinLongest {
    // [snippet:kotlin]
    /** The number of steps from n to 1: a tail-recursive function, compiled to a loop. */
    private tailrec fun steps(n: Long, count: Int = 0): Int = when {
        n == 1L -> count
        n % 2 == 0L -> steps(n / 2, count + 1)
        else -> steps(3 * n + 1, count + 1)
    }

    /** Returns start * 1000 + steps for the longest chain that starts below limit. */
    @JvmStatic
    fun longest(limit: Int): Long {
        val (start, count) = (1L until limit).asSequence().map { it to steps(it) }.maxBy { it.second }
        return start * 1000 + count
    }
    // [/snippet]
}
