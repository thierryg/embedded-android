/*
 * ReportProvider.java - the entrance of the application, for the test:
 *
 *   adb shell content call --uri content://org.example.greeting.app.jar --method direct
 *
 * The same class files are in every package. What changes is where the class Greeting comes from:
 * the package itself, a file of the system, another package, another process, or a file that the
 * application loads.
 */
package org.example.greeting.app;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;

/** Runs one of the ways to use the library, and returns lines of text. */
public final class ReportProvider extends ContentProvider {
    /** Nothing to prepare. */
    @Override
    public boolean onCreate() {
        return true;
    }

    /** The method is the name of a way; the answer is a text, also when the way fails. */
    @Override
    public Bundle call(String method, String arg, Bundle extras) {
        String report;
        try {
            report = switch (method) {
                case "direct" -> Direct.report();
                case "ui" -> Ui.report(getContext());
                case "remote" -> Remote.report(getContext());
                case "dynamic" -> Dynamic.report(getContext(), arg);
                case "native" -> PublicNative.report();
                case "loaders" -> Loaders.chain(getContext().getClassLoader());
                default -> "unknown method " + method;
            };
        } catch (Exception | LinkageError e) {      // a missing class is an error, not an exception
            Throwable cause = e.getCause();
            report = "failure " + e + (cause == null ? "" : "\ncause " + cause);
        }
        Bundle result = new Bundle();
        result.putString("report", "\n" + report + "\n");
        return result;
    }

    /** Not used: this provider has no tables. */
    @Override
    public Cursor query(Uri uri, String[] columns, String where, String[] values, String order) {
        return null;
    }

    /** Not used. */
    @Override
    public String getType(Uri uri) {
        return null;
    }

    /** Not used. */
    @Override
    public Uri insert(Uri uri, ContentValues values) {
        return null;
    }

    /** Not used. */
    @Override
    public int delete(Uri uri, String where, String[] values) {
        return 0;
    }

    /** Not used. */
    @Override
    public int update(Uri uri, ContentValues values, String where, String[] whereValues) {
        return 0;
    }
}
