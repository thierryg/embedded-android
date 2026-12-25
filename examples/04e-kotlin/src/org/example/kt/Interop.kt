/*
 * Interop.kt - what a Kotlin library writes so that a Java program can use it (InteropUse.java).
 */
package org.example.kt

import java.io.IOException

/* [snippet:interop] */
class Client @JvmOverloads constructor(val host: String, val port: Int = 443) {
    companion object {
        @JvmStatic fun local() = Client("localhost")        // Client.local() in Java
        fun remote() = Client("example.org")                // Client.Companion.remote()
        const val LIMIT = 5                                 // Client.LIMIT
        @JvmField val DEFAULT = Client("default", 1)        // a field, without a getter
    }

    @Throws(IOException::class)                             // or javac refuses the catch block
    fun open(): Unit = throw IOException("$host:$port")

    @get:JvmName("isReady") val ready = false               // the name of the getter
}

/** An interface with one method, that both languages can implement with a lambda. */
fun interface Listener {
    fun onValue(value: Int)
}
/* [/snippet] */

/** Java gave a null where the type says String: the check fails at the border. */
fun nameLength(name: String): Int = name.length

/** The type of a value that comes from Java is "String!": the compiler does not check it. */
fun platformType(): String = try {
    InteropUse.maybe(false).length.toString()
} catch (e: NullPointerException) {
    "NullPointerException in Kotlin"
}
