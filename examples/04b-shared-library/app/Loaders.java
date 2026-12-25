/*
 * Loaders.java - where a class comes from.
 *
 * On Android, a class does not know its file: Class.getProtectionDomain() returns null. But its
 * class loader has a printable form that lists the files where it searches.
 */
package org.example.greeting.app;

import java.util.regex.Matcher;
import java.util.regex.Pattern;

/** Describes class loaders. */
final class Loaders {
    private static final Pattern FILE = Pattern.compile("(?:zip|dex) file \"([^\"]*)\"");

    /** No instance. */
    private Loaders() {}

    // [snippet:loaders]
    /** One line for a loader: its class, its identity and its files. */
    static String describe(ClassLoader loader) {
        StringBuilder line = new StringBuilder(loader.getClass().getSimpleName());
        line.append('@').append(Integer.toHexString(System.identityHashCode(loader)));
        Matcher file = FILE.matcher(loader.toString());
        while (file.find()) {
            line.append(' ').append(file.group(1));
        }
        return line.toString();
    }

    /** The loader that defined a class, and whether it is the one of the application. */
    static String of(Class<?> type) {
        ClassLoader loader = type.getClassLoader();
        boolean ours = loader == Loaders.class.getClassLoader();
        String same = ours ? "same loader as" : "NOT the loader of";
        return describe(loader) + "\n        " + same + " the application";
    }
    // [/snippet]

    /** The loader of the application and its parents. */
    static String chain(ClassLoader loader) {
        StringBuilder lines = new StringBuilder();
        for (ClassLoader l = loader; l != null; l = l.getParent()) {
            lines.append(lines.length() == 0 ? "loader " : "\nparent ").append(describe(l));
        }
        return lines.toString();
    }
}
