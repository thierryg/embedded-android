/*
 * KotlinPrimer.kt - the same ideas in Kotlin, called from the Java program.
 *
 * Both languages give the same DEX code and call each other directly. A function outside of any
 * class becomes a static method of the class KotlinPrimerKt, named after the file.
 */
package org.example.primer

/* [snippet:kotlin] */
/** A data class with its constructor: val is read-only, var may change. */
data class Reading(val name: String, var value: Int = 0)

/** An extension: a function that is called like a method of a class that we do not own. */
fun Int.hex(): String = "0x" + toString(16)

/** The type String? admits null, String does not: the compiler asks for a test. */
fun length(text: String?): Int = text?.length ?: -1

/** Called by Primer.main(). The parameter is a Java object: read() is a Java method. */
fun kotlin(sensor: Primer.Sensor) {
    val reading = Reading("constant", sensor.read())
    val copy = reading.copy(value = 255)
    println("$reading, ${copy.value.hex()}, equal: ${reading == copy}")     // == calls equals()

    val kind = when (reading.value) {       // an expression, without fall-through
        in 0..9 -> "one digit"
        else -> "more"
    }
    println("$kind, ${length("abc")}, ${length(null)}")
    println(listOf(3, 1, 2).filter { it > 1 }.sorted().joinToString())
}
/* [/snippet] */
