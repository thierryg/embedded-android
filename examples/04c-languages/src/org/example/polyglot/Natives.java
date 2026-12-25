// Natives.java: one native method for each language that is compiled to a library.
package org.example.polyglot;

/**
 * The runtime looks for the function Java_org_example_polyglot_Natives_NAME in the libraries that
 * the class loader has opened. It does not know, and cannot know, in which language it is written.
 */
final class Natives {
    private Natives() {}

    // [snippet:natives]
    static native long c(int limit);
    static native long cpp(int limit);
    static native long rust(int limit);
    static native long golang(int limit);
    static native long pascal(int limit);
    static native long nim(int limit);
    // Interpreters: the second argument is the script, or the file that contains it.
    static native long lua(int limit, String script);
    static native long quickjs(int limit, String script);
    static native long python(int limit, String zip);
    // [/snippet]
}
