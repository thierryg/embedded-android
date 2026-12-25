/*
 * Release.java - an update offered by the server: the content of release.json.
 *
 * The file is produced from the OTA package by make-release.py. It says for which device the update is
 * made, how recent it is, and where payload.bin is INSIDE the package: update_engine reads the
 * payload directly in the archive, so nothing is ever unpacked on the device.
 */
package org.example.opal.updater;

import android.os.Build;
import java.io.IOException;
import java.io.InputStream;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** An immutable description, checked as soon as it is created. */
final class Release {
    private static final int MAX_SIZE = 64 * 1024;      // nobody may fill our memory

    final String json;          // the text received, kept to be saved as is
    final String device;        // ro.product.device of the target
    final String version;       // for the user
    final String build;         // ro.build.version.incremental of the target
    final long timestamp;       // ro.build.date.utc of the target, in seconds
    final String securityPatch;
    final String notes;
    final String url;           // address of the package
    final long offset;          // of payload.bin in the package
    final long size;            // of payload.bin
    final String[] headers;     // lines of payload_properties.txt: hashes and sizes

    /** Read a description, and refuse the one that is incomplete. */
    Release(String json) throws JSONException {
        JSONObject o = new JSONObject(json);
        this.json = json;
        device = o.getString("device");
        version = o.getString("version");
        build = o.getString("build");
        timestamp = o.getLong("timestamp");
        securityPatch = o.optString("securityPatch");
        notes = o.optString("notes");
        url = o.getString("url");
        offset = o.getLong("offset");
        size = o.getLong("size");
        JSONArray lines = o.getJSONArray("headers");
        headers = new String[lines.length()];
        for (int i = 0; i < headers.length; i++) headers[i] = lines.getString(i);
        if (offset < 0 || size <= 0 || headers.length < 4) throw new JSONException("incomplete release");
    }

    /** Download the description. Never call this from the main thread. */
    static Release download(String address) throws IOException, JSONException {
        HttpURLConnection http = (HttpURLConnection) new URL(address).openConnection();
        http.setConnectTimeout(10_000);
        http.setReadTimeout(10_000);
        http.setUseCaches(false);
        try (InputStream in = http.getInputStream()) {
            byte[] body = in.readNBytes(MAX_SIZE + 1);
            if (body.length > MAX_SIZE) throw new IOException("the description is too large");
            return new Release(new String(body, StandardCharsets.UTF_8));
        } finally {
            http.disconnect();
        }
    }

    /* [snippet:reject] */
    /** Say why this release must not be installed here, or return null if it may. */
    String reject() {
        if (!device.equals(Build.DEVICE)) return "made for " + device + ", not for " + Build.DEVICE;
        // Never offer an older system: it could be a signed version with a known hole.
        if (timestamp * 1000 <= Build.TIME) return "the system is up to date";
        return null;
    }
    /* [/snippet] */
}
