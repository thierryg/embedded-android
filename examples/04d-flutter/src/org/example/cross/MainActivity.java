// MainActivity.java: the Android side of the Flutter application.
package org.example.cross;

import android.os.Build;

import io.flutter.embedding.android.FlutterActivity;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugin.common.MethodChannel;

/**
 * FlutterActivity, from the engine, creates the engine, a FlutterView with a SurfaceView, and
 * starts main() of the Dart program. We only add the end of a platform channel.
 */
public class MainActivity extends FlutterActivity {
    // [snippet:handler]
    /** Called when the engine exists, before Dart runs. The handler runs on the main thread. */
    @Override
    public void configureFlutterEngine(FlutterEngine engine) {
        super.configureFlutterEngine(engine);
        new MethodChannel(engine.getDartExecutor().getBinaryMessenger(), "org.example.cross/device")
                .setMethodCallHandler((call, result) -> {
                    if (call.method.equals("describe")) {
                        result.success(Build.MODEL + ", Android " + Build.VERSION.RELEASE);
                    } else {
                        result.notImplemented();
                    }
                });
    }
    // [/snippet]
}
