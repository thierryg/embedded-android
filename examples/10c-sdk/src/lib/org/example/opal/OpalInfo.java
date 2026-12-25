/* OpalInfo.java - the library of the product. Partners get its stubs, never this source. */
package org.example.opal;

import android.os.SystemProperties;

/** Describes the product. */
public final class OpalInfo {
    /** Level of the interface, compiled into the programs that read it. */
    public static final int LEVEL = 2;

    private OpalInfo() {}

    /**
     * Returns the name of the product.
     *
     * @param prefix text to put before the name
     */
    public static String getProduct(String prefix) {
        return prefix + SystemProperties.get("ro.product.name", "unknown");
    }

    /** Returns the full version of the SDK of the device, for example 37.2. */
    public static String getSdkVersion() {
        return SystemProperties.get("ro.build.version.sdk_full", "?");
    }

    /**
     * Returns the name of the hardware. The tag below keeps it out of the interface.
     *
     * @hide
     */
    public static String getHardware() {
        return SystemProperties.get("ro.hardware");
    }
}
