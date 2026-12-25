/*
 * SurfaceActivity.java - a window with a SurfaceView, whose surface is given to the native code.
 */
package org.example.opal.surface;

import android.app.Activity;
import android.os.Bundle;
import android.view.Surface;
import android.view.SurfaceHolder;
import android.view.SurfaceView;

/** Only connects the life of the surface to the native thread. */
public class SurfaceActivity extends Activity implements SurfaceHolder.Callback {
    static {
        System.loadLibrary("opalsurface");
    }

    @Override
    protected void onCreate(Bundle state) {
        super.onCreate(state);
        SurfaceView view = new SurfaceView(this);
        view.getHolder().addCallback(this);
        setContentView(view);
    }

    @Override
    public void surfaceCreated(SurfaceHolder holder) {
        nativeStart(holder.getSurface(), getIntent().getIntExtra("frames", 120));
    }

    @Override
    public void surfaceChanged(SurfaceHolder holder, int format, int width, int height) {}

    /** Must not return before the native thread stops using the surface. */
    @Override
    public void surfaceDestroyed(SurfaceHolder holder) {
        nativeStop();
    }

    private static native void nativeStart(Surface surface, int frames);

    private static native void nativeStop();
}
