/*
 * IOpalListener.aidl - calls from system_server to an application. "oneway": the service
 * never waits for an application, which may be slow, frozen or malicious.
 */
package org.example.opal;

/** @hide */
oneway interface IOpalListener {
    void onLevelChanged(int level);
}
