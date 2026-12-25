/*
 * IOpal.aidl - the interface between the framework and the driver of the opal sensor.
 *
 * Instance: org.example.hardware.opal.IOpal/default
 */
package org.example.hardware.opal;

import org.example.hardware.opal.OpalInfo;
import org.example.hardware.opal.OpalMode;

@VintfStability
interface IOpal {
    /** Service-specific error: the hardware does not answer. */
    const int ERROR_HARDWARE = 1;

    /** What the board has. The answer does not change while the service runs. */
    OpalInfo getInfo();

    /**
     * Change the mode.
     *
     * @throws EX_UNSUPPORTED_OPERATION if the mode is not in OpalInfo.modes.
     */
    void setMode(in OpalMode mode);

    OpalMode getMode();

    /**
     * Measure the temperature, in thousandths of a degree Celsius.
     *
     * @throws EX_ILLEGAL_STATE in the mode OFF.
     * @throws EX_SERVICE_SPECIFIC with ERROR_HARDWARE.
     */
    int readTemperature();

    /**
     * Measure several times. Added in version 2.
     *
     * @throws EX_ILLEGAL_ARGUMENT if count is not between 1 and 100.
     * @throws the errors of readTemperature().
     */
    int[] readTemperatures(in int count);
}
