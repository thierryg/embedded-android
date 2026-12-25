/*
 * Ui.java - the Android part of the library: its resource, and its native code.
 */
package org.example.greeting.app;

import android.content.Context;
import org.example.greeting.ui.GreetingUi;

/** Calls the class GreetingUi, which is in the AAR and in the library installed as a package. */
final class Ui {
    /** No instance. */
    private Ui() {}

    /** The first byte of the identifier says how the resource was linked. */
    static String report(Context context) {
        String title = GreetingUi.title(context) + String.format("\nresource 0x%08x", GreetingUi.titleId());
        String pages;
        try {
            pages = "native code: pages of " + GreetingUi.pageSize() + " bytes";
        } catch (UnsatisfiedLinkError e) {
            pages = "native code: " + e.getMessage();
        }
        return title + "\n" + pages + "\nloaded " + Loaders.of(GreetingUi.class);
    }
}
