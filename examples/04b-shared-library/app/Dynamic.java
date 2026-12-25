/*
 * Dynamic.java - the library as a file that the application loads itself, and the two rules
 * that limit it: a DEX file must be read-only since the target level 34, a native library
 * since the target level 37.
 */
package org.example.greeting.app;

import android.content.Context;
import android.content.pm.ApplicationInfo;
import dalvik.system.DexClassLoader;
import java.io.File;
import java.io.FileOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;

/** Loads assets/greeting.jar, then the class Greeting by its name. */
final class Dynamic {
    /** No instance. */
    private Dynamic() {}

    // [snippet:dynamic]
    /** Copies the file out of the package; "writable" keeps it writable, which is refused. */
    static String report(Context context, String mode) throws Exception {
        File file = copy(context, "greeting.jar", !"writable".equals(mode));
        DexClassLoader loader =
                new DexClassLoader(file.getPath(), null, null, context.getClassLoader());
        Class<?> greeting = loader.loadClass("org.example.greeting.Greeting");
        Object text = greeting.getMethod("hello", String.class).invoke(null, "client");
        return text + "\nloaded " + Loaders.of(greeting) + "\n" + nativeRule(context);
    }
    // [/snippet]

    /** A file of the assets in the private directory of the application. */
    private static File copy(Context context, String name, boolean readOnly) throws IOException {
        File file = new File(context.getCodeCacheDir(), name);
        file.delete();                              // a copy of the last call may be read-only
        try (InputStream in = context.getAssets().open(name);
                OutputStream out = new FileOutputStream(file)) {
            // Before the first byte: only this open descriptor can still write.
            if (readOnly && !file.setReadOnly()) {
                throw new IOException("setReadOnly() failed");
            }
            in.transferTo(out);
        }
        return file;
    }

    /** The same test for a native library, with System.load(). */
    private static String nativeRule(Context context) throws IOException {
        StringBuilder text = new StringBuilder();
        for (boolean readOnly : new boolean[] {false, true}) {
            String result;
            try {
                System.load(copy(context, "libpublic.so", readOnly).getPath());
                result = "loaded";
            } catch (UnsatisfiedLinkError e) {
                result = "refused, " + e.getMessage();
            }
            text.append(readOnly ? "\nread-only .so: " : "writable .so: ").append(result);
        }
        return text.toString();
    }
}
