/*
 * OpalMode.aidl - how the opal sensor works. A new value may be added in a later version: a
 * receiver must accept a number that it does not know.
 */
package org.example.hardware.opal;

@VintfStability
@Backing(type="int")
enum OpalMode {
    OFF = 0,
    LOW_POWER = 1,
    FULL = 2,
}
