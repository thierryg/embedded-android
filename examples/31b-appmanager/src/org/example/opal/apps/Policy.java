/*
 * Policy.java - what the owner of the device wants: the content of policy.json.
 *
 * The first file that exists is used:
 *   files/policy.json            received from a server, or written by the test
 *   /product/etc/opal/policy.json    installed by the manufacturer
 *   assets/policy.json           inside this application
 */
package org.example.opal.apps;

import android.content.Context;
import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/** A list of rules; an application without a rule is left alone. */
record Policy(boolean showAtBoot, List<Rule> rules) {

    /** What we want for a package. */
    enum Wish { REQUIRED, FORBIDDEN, DISABLED, SUSPENDED }

    /** One line of the policy. Source is a file name in the repository, or an http(s) address. */
    record Rule(String name, Wish wish, long version, String source, String sha256, boolean autostart) { }

    /** Read the policy in force. An unreadable policy is an error: applying half of it is worse. */
    static Policy load(Context context) throws IOException, JSONException {
        for (File file : new File[] {new File(context.getFilesDir(), "policy.json"),
                                     new File("/product/etc/opal/policy.json")}) {
            if (!file.exists()) continue;
            try (InputStream in = new FileInputStream(file)) {
                return parse(in);
            }
        }
        try (InputStream in = context.getAssets().open("policy.json")) {
            return parse(in);
        }
    }

    /** Convert the text to rules. */
    private static Policy parse(InputStream in) throws IOException, JSONException {
        JSONObject root = new JSONObject(new String(in.readAllBytes(), StandardCharsets.UTF_8));
        JSONArray apps = root.getJSONArray("apps");
        List<Rule> rules = new ArrayList<>();
        for (int i = 0; i < apps.length(); i++) {
            JSONObject a = apps.getJSONObject(i);
            Wish wish;
            try {
                wish = Wish.valueOf(a.getString("rule").toUpperCase());
            } catch (IllegalArgumentException e) {
                throw new JSONException("unknown rule: " + a.getString("rule"));
            }
            rules.add(new Rule(a.getString("package"), wish, a.optLong("version"),
                    a.optString("source"), a.optString("sha256"), a.optBoolean("autostart")));
        }
        return new Policy(root.optBoolean("showAtBoot"), rules);
    }

    /** Return the rule of a package, or null. */
    Rule ruleOf(String name) {
        for (Rule rule : rules) if (rule.name().equals(name)) return rule;
        return null;
    }
}
