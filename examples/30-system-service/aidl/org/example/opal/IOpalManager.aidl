/*
 * IOpalManager.aidl - the Binder interface between OpalManager (in the process of an
 * application) and OpalService (in system_server). Only these two classes may use it:
 * both sides are always built together, so the interface can change at each release.
 */
package org.example.opal;

import org.example.opal.IOpalListener;

/** @hide */
interface IOpalManager {
    /** Returns the current level, 0 to 100. */
    int getLevel();

    /** Changes the level. Needs the permission org.example.opal.permission.CONTROL. */
    void setLevel(int level);

    /** Asks to be told of the changes; the death of the client removes its listener. */
    void addListener(IOpalListener listener);
    void removeListener(IOpalListener listener);
}
