// Sample.aidl - a structured parcelable: one measurement of the fictional device "opal".
package org.example.opal;

import org.example.opal.Unit;

parcelable Sample {
    int channel;
    Unit unit = Unit.NONE;
    float value;
    long timeNs;
    @nullable @utf8InCpp String label;
}
