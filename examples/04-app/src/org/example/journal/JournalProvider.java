/*
 * JournalProvider.java - the content provider: a table of events, open to other processes.
 *
 * Every component of the application adds a line to this journal. "content query" then shows,
 * from the shell, which callbacks ran, in which process, and in what order.
 */
package org.example.journal;

import android.app.Application;
import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.Context;
import android.database.Cursor;
import android.database.sqlite.SQLiteDatabase;
import android.net.Uri;
import android.os.Process;

public class JournalProvider extends ContentProvider {
    static final Uri EVENTS = Uri.parse("content://org.example.journal/events");
    private SQLiteDatabase db;

    /** The columns of one event. */
    private static ContentValues row(String event) {
        ContentValues row = new ContentValues();
        row.put("event", event);
        row.put("process", Application.getProcessName());
        row.put("pid", Process.myPid());
        return row;
    }

    /** Add one event, from any component and from any process of the application. */
    static void log(Context context, String event) {
        context.getContentResolver().insert(EVENTS, row(event));
    }

    /**
     * Runs when the process starts, before Application.onCreate(): keep it short. The provider
     * is not published yet: log() would ask the system for it, and wait for itself.
     */
    @Override
    public boolean onCreate() {
        db = getContext().openOrCreateDatabase("journal.db", Context.MODE_PRIVATE, null);
        db.execSQL("CREATE TABLE IF NOT EXISTS events"
                + " (_id INTEGER PRIMARY KEY, event TEXT, process TEXT, pid INTEGER)");
        db.insert("events", null, row("Provider.onCreate"));
        return true;
    }

    /** Read the events. This runs in a Binder thread, not in the main thread. */
    @Override
    public Cursor query(Uri uri, String[] columns, String where, String[] args, String order) {
        return db.query("events", columns, where, args, null, null, order != null ? order : "_id");
    }

    /** Add a row and give its URI. */
    @Override
    public Uri insert(Uri uri, ContentValues values) {
        return Uri.withAppendedPath(EVENTS, Long.toString(db.insert("events", null, values)));
    }

    /** Remove rows: the test empties the journal. */
    @Override
    public int delete(Uri uri, String where, String[] args) {
        return db.delete("events", where, args);
    }

    /** The journal is never changed. */
    @Override
    public int update(Uri uri, ContentValues values, String where, String[] args) {
        throw new UnsupportedOperationException();
    }

    /** The MIME type of a list of events. */
    @Override
    public String getType(Uri uri) {
        return "vnd.android.cursor.dir/vnd.org.example.journal.event";
    }
}
