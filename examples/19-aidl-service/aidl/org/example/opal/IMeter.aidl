// IMeter.aidl - the interface of the service "opal.meter".
package org.example.opal;

import org.example.opal.ISampleListener;
import org.example.opal.Sample;

interface IMeter {
    /** Number of channels of the device. */
    const int CHANNELS = 4;
    /** Service-specific error: no such channel. */
    const int ERROR_BAD_CHANNEL = 1;

    /** Measure one channel now. */
    Sample read(int channel);

    /** Call the listener COUNT times, one time every PERIODMS milliseconds. */
    void subscribe(in ISampleListener listener, int periodMs, int count);

    /** Attach a label to the next samples. The caller does not wait. */
    oneway void setLabel(@utf8InCpp String label);

    /** The log of the service, as an open file. */
    ParcelFileDescriptor openLog();

    /** Return the same bytes: used to measure the cost of a call. */
    byte[] echo(in byte[] data);
}
