/*
 * OpalService.java - the lifecycle of the service: the class that system_server creates. Its
 * name is in the array config_deviceSpecificSystemServices of the framework (see overlay/).
 */
package org.example.opal.server;

import android.content.Context;
import android.util.Log;
import com.android.server.SystemService;

/** Starts the opal service in system_server. */
/* [snippet:lifecycle] */
public final class OpalService extends SystemService {
    private OpalServiceImpl mImpl;

    /** Called by SystemServiceManager through reflection: this signature is mandatory. */
    public OpalService(Context context) {
        super(context);
    }

    /** Creates the Binder object and gives it to servicemanager. Must be fast. */
    @Override
    public void onStart() {
        mImpl = new OpalServiceImpl(new OpalServiceImpl.Injector(getContext()));
        publishBinderService("opal", mImpl);
    }

    /** Called at the steps of the boot that follow onStart(), on any thread. */
    @Override
    public void onBootPhase(int phase) {
        if (phase == PHASE_DEVICE_SPECIFIC_SERVICES_READY) { // 500 is already over
            mImpl.restoreLevel();
        } else if (phase == PHASE_BOOT_COMPLETED) {
            Log.i(OpalServiceImpl.TAG, "boot completed, level " + mImpl.getLevel());
        }
    }
}
/* [/snippet] */
