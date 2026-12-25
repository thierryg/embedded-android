// WebActivity.java: the same screen in HTML, as Cordova and Capacitor do, without their plugins.
package org.example.baseline;

import android.app.Activity;
import android.os.Build;
import android.os.Bundle;
import android.webkit.JavascriptInterface;
import android.webkit.WebResourceRequest;
import android.webkit.WebResourceResponse;
import android.webkit.WebView;
import android.webkit.WebViewClient;

import java.io.IOException;

/** One WebView that fills the window. The page is a file of the package. */
public class WebActivity extends Activity {
    /** Object that the page can call: the simplest bridge between JavaScript and Java. */
    static final class Bridge {
        /** Runs on a thread of the WebView, not on the main thread. */
        @JavascriptInterface
        public String describe() {
            return Build.MODEL + ", Android " + Build.VERSION.RELEASE;
        }
    }

    // [snippet:web]
    /** Creates the WebView and serves the page from assets/ under a private https origin. */
    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        WebView web = new WebView(this);
        web.getSettings().setJavaScriptEnabled(true);
        web.addJavascriptInterface(new Bridge(), "device");
        web.setWebViewClient(new WebViewClient() {
            /** Answers from the package; nothing goes to the network. */
            @Override
            public WebResourceResponse shouldInterceptRequest(WebView view, WebResourceRequest request) {
                try {
                    return new WebResourceResponse("text/html", "utf-8", getAssets().open("index.html"));
                } catch (IOException e) {
                    return null;
                }
            }

            /** The page is complete: the system may report the start as finished. */
            @Override
            public void onPageFinished(WebView view, String url) {
                view.postVisualStateCallback(0, new WebView.VisualStateCallback() {
                    @Override
                    public void onComplete(long id) {
                        reportFullyDrawn();
                    }
                });
            }
        });
        web.loadUrl("https://app.example/index.html");
        setContentView(web);
    }
    // [/snippet]
}
