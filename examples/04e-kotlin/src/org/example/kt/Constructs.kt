/*
 * Constructs.kt - one example of each construction of Kotlin. show.sh compiles this file and
 * prints the class files that the compiler generates for it.
 */
package org.example.kt

/* [snippet:constructs] */
/** Null safety: the type says whether null is possible. */
fun shout(text: String): String = text.uppercase()

/** Default arguments. */
fun connect(host: String, port: Int = 443, retry: Boolean = true): String = "$host:$port/$retry"

/** A data class: constructor, properties, and the methods that a value needs. */
data class Point(val x: Int, var y: Int)

/** An extension: a function that is called like a method of the class. */
fun Point.norm1(): Int = Math.abs(x) + Math.abs(y)

/** A value class: a type for the compiler, an int in the memory. */
@JvmInline value class Millis(val value: Int)

/** The type Millis disappears from the signature. */
fun pause(time: Millis): Int = time.value * 2

/** A closed hierarchy: when() is complete without an else branch. */
sealed interface Event
data class Key(val code: Int) : Event
data object Quit : Event

/** when() on types. */
fun describe(e: Event): String = when (e) {
    is Key -> "key ${e.code}"
    Quit -> "quit"
}

/** A function that takes a function. */
fun twice(n: Int, f: (Int) -> Int): Int = f(f(n))

/** The same one, copied into its callers with its argument. */
inline fun twiceInline(n: Int, f: (Int) -> Int): Int = f(f(n))

/** Calls both: only the first call needs an object. */
fun callers(k: Int): Int = twice(3) { it + k } + twiceInline(3) { it + k }

/** Static members of the Java world. */
class Radio {
    companion object {
        const val LIMIT = 7
        fun reset(): Int = LIMIT
        @JvmStatic fun close(): Int = 0
    }

    /** Computed at the first read, with a lock. */
    val name: String by lazy { "radio" }
}
/* [/snippet] */
