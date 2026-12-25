// ISampleListener.aidl - the callback: implemented by the client, called by the service.
package org.example.opal;

import org.example.opal.Sample;

oneway interface ISampleListener {
    void onSample(in Sample sample);
}
