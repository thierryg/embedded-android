/*
 * Greeting.java - the library that this example shares in several ways.
 *
 * It is plain Java: it uses nothing of Android, so the same class file can go into a JAR, an
 * AAR, a package, a file of /system/framework or a service. build.sh compiles it twice and
 * changes the number VERSION, to have something to update.
 */
package org.example.greeting;

/** Says hello, and says which version of the library speaks. */
public final class Greeting {
    /**
     * The version, as a constant. The compiler of a client copies the value of a constant into
     * the client: this field tells which version the client was compiled against.
     */
    public static final int VERSION = 1;

    /** No instance: the class has static methods only. */
    private Greeting() {}

    /** The version that really runs: the client asks for it at run time. */
    public static int version() {
        return VERSION;
    }

    /** The service of this library. */
    public static String hello(String name) {
        return "Hello " + name + ", from version " + version();
    }
}
