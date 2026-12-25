// Words.java - a provider that answers with a string of the resources, in the language asked.
package org.example.splits;

import android.content.ContentProvider;
import android.content.ContentValues;
import android.content.res.Configuration;
import android.database.Cursor;
import android.net.Uri;
import android.os.Bundle;
import java.util.Arrays;
import java.util.Locale;

public class Words extends ContentProvider {
    /** Called by "content call --method LANGUAGE": the text, and the files of the application. */
    @Override
    public Bundle call(String language, String arg, Bundle extras) {
        Configuration c = new Configuration(getContext().getResources().getConfiguration());
        c.setLocale(Locale.forLanguageTag(language));
        Bundle answer = new Bundle();
        answer.putString("hello", getContext().createConfigurationContext(c).getString(R.string.hello));
        answer.putString("splits",
                Arrays.toString(getContext().getApplicationInfo().splitNames));
        return answer;
    }

    /** Nothing to prepare. */
    @Override
    public boolean onCreate() {
        return true;
    }

    /** Not used. */
    @Override
    public Cursor query(Uri u, String[] p, String s, String[] a, String o) {
        return null;
    }

    /** Not used. */
    @Override
    public String getType(Uri u) {
        return null;
    }

    /** Not used. */
    @Override
    public Uri insert(Uri u, ContentValues v) {
        return null;
    }

    /** Not used. */
    @Override
    public int delete(Uri u, String s, String[] a) {
        return 0;
    }

    /** Not used. */
    @Override
    public int update(Uri u, ContentValues v, String s, String[] a) {
        return 0;
    }
}
