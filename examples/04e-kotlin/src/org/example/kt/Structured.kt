/*
 * Structured.kt - structured concurrency and Flow, with the library kotlinx.coroutines.
 */
package org.example.kt

import java.util.concurrent.CountDownLatch
import kotlin.system.measureTimeMillis
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.flow.flow
import kotlinx.coroutines.flow.flowOn
import kotlinx.coroutines.flow.map
import kotlinx.coroutines.launch
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeoutOrNull

/* [snippet:scope] */
/** Two children in one scope: the failure of one cancels the other, then reaches the caller. */
suspend fun loadBoth(): String = coroutineScope {
    val slow = async<String> {
        try {
            awaitCancellation()                     // for example, a read that never answers
        } finally {
            println("slow: cancelled, resources closed")
        }
    }
    val broken = async<String> {
        delay(20)
        throw IllegalStateException("no such sensor")
    }
    slow.await() + broken.await()
}
/* [/snippet] */

/* [snippet:flow] */
/** A cold stream of values: nothing runs before collect(). */
fun samples(count: Int) = flow {
    for (i in 1..count) {
        delay(5)
        emit(i)                                     // suspends until the collector is ready
    }
}
/* [/snippet] */

/** Start "count" coroutines that wait, and as many threads, and compare the time. */
fun cost(count: Int) {
    val coroutines = measureTimeMillis {
        runBlocking(Dispatchers.Default) { repeat(count) { launch { delay(200) } } }
    }
    val threads = measureTimeMillis {
        val done = CountDownLatch(count)
        repeat(count) { Thread({ Thread.sleep(200); done.countDown() }, "t$it").start() }
        done.await()
    }
    println("$count tasks that wait 200 ms: coroutines $coroutines ms, threads $threads ms")
}

/** Run everything. */
fun structuredDemo() = runBlocking {
    try {
        loadBoth()
    } catch (e: IllegalStateException) {
        println("caller: ${e.message}")
    }
    /* [snippet:cancel] */
    val result = withTimeoutOrNull(100) {
        try {
            withLoop()
        } catch (e: CancellationException) {
            println("the loop was cancelled")
            throw e                                 // never swallow it
        }
    }
    println("result of the timeout: $result")
    /* [/snippet] */
    samples(3).map { it * it }.flowOn(Dispatchers.Default).collect { println("flow: $it") }
    cost(2000)
}

/** Work that cooperates: delay() is a suspension point, so it can be cancelled there. */
private suspend fun withLoop(): Int {
    var n = 0
    while (true) {
        n++
        delay(10)
    }
}
