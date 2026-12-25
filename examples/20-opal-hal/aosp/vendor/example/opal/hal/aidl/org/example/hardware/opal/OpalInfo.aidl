/*
 * OpalInfo.aidl - what the board has. New fields go at the end, with a default value.
 */
package org.example.hardware.opal;

import org.example.hardware.opal.OpalMode;

@VintfStability
parcelable OpalInfo {
    @utf8InCpp String model;
    int firmware;
    /** The modes that setMode() accepts. */
    OpalMode[] modes;
}
