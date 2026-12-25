/*
 * InteropUse.java - the same library, seen from Java.
 */
package org.example.kt;

import java.io.IOException;

public class InteropUse {
    /** A Java method without a nullness annotation. */
    public static String maybe(boolean yes) {
        return yes ? "value" : null;
    }

    /** Use the Kotlin classes, and cross the border with a null. */
    static void demo() {
        Client a = new Client("host");                      // the overload with one argument
        Client b = Client.local(), c = Client.Companion.remote();
        System.out.println(a.getPort() + " " + b.getHost() + " " + c.getHost() + " " + Client.LIMIT
                + " " + Client.DEFAULT.getPort() + " " + a.isReady());
        try {
            a.open();
        } catch (IOException e) {
            System.out.println("caught in Java: " + e.getMessage());
        }
        Listener listener = value -> System.out.println("value " + value);
        listener.onValue(3);
        try {
            InteropKt.nameLength(maybe(false));
        } catch (NullPointerException e) {
            System.out.println("Java to Kotlin: " + e.getMessage());
        }
        System.out.println("Kotlin from Java: " + InteropKt.platformType());
    }
}
