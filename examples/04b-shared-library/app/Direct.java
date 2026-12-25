/*
 * Direct.java - the library used as a class: in the package, or shared by <uses-library> or
 * <uses-static-library>. The code of the client is the same, the manifest changes.
 */
package org.example.greeting.app;

import org.example.greeting.Greeting;

/** Calls the class Greeting, whatever file it comes from. */
final class Direct {
    /** No instance. */
    private Direct() {}

    // [snippet:direct]
    /** The constant VERSION was copied into this file by javac; version() is a real call. */
    static String report() {
        return Greeting.hello("client")
                + "\ncompiled against version " + Greeting.VERSION
                + ", runs version " + Greeting.version()
                + "\nloaded " + Loaders.of(Greeting.class);
    }
    // [/snippet]
}
