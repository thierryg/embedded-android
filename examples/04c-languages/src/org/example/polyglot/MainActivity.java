// MainActivity.java: runs the same function in each language, and shows a table.
package org.example.polyglot;

import android.app.Activity;
import android.graphics.Typeface;
import android.os.Bundle;
import android.os.SystemClock;
import android.util.Log;
import android.webkit.WebView;
import android.webkit.WebViewClient;
import android.widget.TextView;

import java.io.File;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.StandardCopyOption;
import java.util.Collections;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;

/** Every line of the table: language, result, time of the first call, best time, size. */
public class MainActivity extends Activity {
    static final String TAG = "polyglot";
    static final int LIMIT = 30000;
    static final int ROUNDS = 5;

    /** A version of the function. */
    interface Version {
        long longest(int limit) throws Exception;
    }

    /** A step that prepares a version: open a library, for example. */
    interface Step {
        void run() throws Exception;
    }

    private TextView text;
    private WebView web;

    /** Creates the only view, then leaves the main thread free. */
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        text = new TextView(this);
        text.setTypeface(Typeface.MONOSPACE);
        text.setTextSize(11);
        text.setPadding(24, 120, 24, 24);
        setContentView(text);
        new Thread(this::runAll, "polyglot").start();
    }

    // [snippet:versions]
    /** Runs all the versions that the package contains. */
    private void runAll() {
        show(String.format("%-14s %12s %9s %9s %9s", "language", "result", "first ms", "best ms", "KB"));
        measure("Java", "classes2.dex", () -> {}, JavaLongest::longest);
        measure("Kotlin", "classes3.dex", () -> {}, KotlinLongest::longest);
        measure("Clojure", "classes4.dex", () -> {}, this::clojure);
        library("C", "c", Natives::c);
        library("C++", "cpp", Natives::cpp);
        library("Rust", "rust", Natives::rust);
        library("Go", "golang", Natives::golang);
        library("Pascal", "pascal", Natives::pascal);
        library("Nim", "nim", Natives::nim);
        library("Lua", "lua", limit -> Natives.lua(limit, asset("longest.lua")));
        library("JS QuickJS", "quickjs", limit -> Natives.quickjs(limit, asset("longest.js")));
        measure("JS WebView", "assets/longest.js", this::openPage, this::webView);
        library("Python", "python", limit -> Natives.python(limit, pythonHome()));
        show("done");
    }
    // [/snippet]

    /** The same for a language compiled to liblongest_NAME.so. */
    private void library(String language, String name, Version version) {
        measure(language, "liblongest_" + name + ".so", () -> System.loadLibrary("longest_" + name), version);
    }

    // [snippet:measure]
    /** Measures one version; "first" contains the load of the library and the start of a runtime. */
    private void measure(String language, String file, Step prepare, Version version) {
        try {
            long size = sizeInPackage(file, language);
            if (size < 0) {
                show(String.format("%-14s %12s", language, "not built"));
                return;
            }
            long start = SystemClock.elapsedRealtimeNanos();
            prepare.run();
            long result = version.longest(LIMIT);
            long first = SystemClock.elapsedRealtimeNanos() - start;
            long best = Long.MAX_VALUE;
            for (int i = 0; i < ROUNDS; i++) {
                start = SystemClock.elapsedRealtimeNanos();
                version.longest(LIMIT);
                best = Math.min(best, SystemClock.elapsedRealtimeNanos() - start);
            }
            show(String.format("%-14s %6d (%d) %9.1f %9.1f %9.1f", language, result / 1000,
                    result % 1000, first / 1e6, best / 1e6, size / 1024.0));
        } catch (Exception | LinkageError e) {
            show(String.format("%-14s failed: %s", language, e));
        }
    }
    // [/snippet]

    /** Bytes that the files of a language take in the package, or -1 if the first one is absent. */
    private long sizeInPackage(String file, String language) throws IOException {
        long size = 0;
        boolean found = false;
        try (ZipFile apk = new ZipFile(getPackageCodePath())) {
            for (ZipEntry entry : Collections.list(apk.entries())) {
                String name = entry.getName();
                boolean main = name.equals(file) || name.endsWith("/" + file);
                found |= main;
                if (main || language.equals("Python") && name.contains("python3")
                        || language.equals("Clojure") && name.startsWith("clojure/")) {
                    size += entry.getCompressedSize();
                }
            }
        }
        return found ? size : -1;
    }

    /** Clojure: find the function by its name, as any Java program does. */
    private long clojure(int limit) {
        clojure.java.api.Clojure.var("clojure.core", "require")
                .invoke(clojure.java.api.Clojure.read("longest"));
        return (Long) clojure.java.api.Clojure.var("longest", "longest").invoke(limit);
    }

    // [snippet:webview]
    /** Creates a WebView, which only the main thread may do, and waits for an empty page. */
    private void openPage() throws Exception {
        CompletableFuture<Void> ready = new CompletableFuture<>();
        String page = "<html><script>" + asset("longest.js") + "</script></html>";
        runOnUiThread(() -> {
            web = new WebView(this);
            web.getSettings().setJavaScriptEnabled(true);
            web.setWebViewClient(new WebViewClient() {
                /** The scripts of the page have been run. */
                @Override
                public void onPageFinished(WebView view, String url) {
                    ready.complete(null);
                }
            });
            web.loadDataWithBaseURL(null, page, "text/html", "utf-8", null);
        });
        ready.get(20, TimeUnit.SECONDS);
    }

    /** Sends an expression to the renderer process; the answer arrives as JSON text. */
    private long webView(int limit) throws Exception {
        CompletableFuture<String> answer = new CompletableFuture<>();
        runOnUiThread(() -> web.evaluateJavascript("longest(" + limit + ")", answer::complete));
        return Long.parseLong(answer.get(20, TimeUnit.SECONDS));
    }
    // [/snippet]

    /** The text of a file of assets/. */
    private String asset(String name) throws IOException {
        try (InputStream in = getAssets().open(name)) {
            return new String(in.readAllBytes(), StandardCharsets.UTF_8);
        }
    }

    /** Copies the library of Python out of the package: CPython reads files, not assets. */
    private String pythonHome() throws IOException {
        File zip = new File(getCodeCacheDir(), "python3.zip");
        if (!zip.exists()) {
            try (InputStream in = getAssets().open("python3.zip")) {
                Files.copy(in, zip.toPath(), StandardCopyOption.REPLACE_EXISTING);
            }
        }
        return zip.getPath();
    }

    /** Adds a line to the screen and to the log. */
    private void show(String line) {
        Log.i(TAG, line);
        runOnUiThread(() -> text.append(line + "\n"));
    }
}
