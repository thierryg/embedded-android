/*
 * Suspend.kt - coroutines with the standard library only: what the compiler and a dispatcher do.
 *
 * The language gives "suspend" and the interface Continuation. Everything else (launch, delay,
 * Flow) is the library kotlinx.coroutines; here a dispatcher is written by hand in a few lines.
 */
package org.example.kt

import android.os.Handler
import android.os.HandlerThread
import java.util.concurrent.CountDownLatch
import kotlin.coroutines.Continuation
import kotlin.coroutines.ContinuationInterceptor
import kotlin.coroutines.CoroutineContext
import kotlin.coroutines.startCoroutine
import kotlin.coroutines.suspendCoroutine

/* [snippet:dispatcher] */
/** Resume every coroutine in the thread of a Looper, by posting a message. */
class LooperDispatcher(private val handler: Handler) : ContinuationInterceptor {
    override val key get() = ContinuationInterceptor        // its place in the context

    /** Called once for each coroutine: wrap its continuation. */
    override fun <T> interceptContinuation(continuation: Continuation<T>) = object : Continuation<T> {
        override val context: CoroutineContext get() = continuation.context
        override fun resumeWith(result: Result<T>) {
            handler.post { continuation.resumeWith(result) }
        }
    }
}

/** Suspend without blocking the thread: give the continuation to a timer of the Looper. */
suspend fun pauseFor(handler: Handler, ms: Long): Unit = suspendCoroutine { continuation ->
    handler.postDelayed({ continuation.resumeWith(Result.success(Unit)) }, ms)
}
/* [/snippet] */

/* [snippet:suspend] */
/** Two suspension points: the compiler makes a state machine with three states. */
suspend fun measure(handler: Handler, name: String, log: (String) -> Unit): Int {
    log("$name starts")
    pauseFor(handler, 50)
    log("$name continues")
    pauseFor(handler, 50)
    return name.length
}
/* [/snippet] */

/** Run two coroutines in one thread; their lines alternate. */
fun suspendDemo() {
    val thread = HandlerThread("looper").apply { start() }
    val handler = Handler(thread.looper)
    val done = CountDownLatch(2)
    for (name in listOf("A", "B")) {
        val block: suspend () -> Int = {
            measure(handler, name) { println("[${Thread.currentThread().name}] $it") }
        }
        block.startCoroutine(object : Continuation<Int> {   // called at the end, or on an exception
            override val context: CoroutineContext = LooperDispatcher(handler)
            override fun resumeWith(result: Result<Int>) {
                println("[${Thread.currentThread().name}] $name ends: ${result.getOrThrow()}")
                done.countDown()
            }
        })
    }
    done.await()
    thread.quit()
}
