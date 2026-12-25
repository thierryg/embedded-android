/* Main.java - program of a partner: it uses our library and a hidden class of the platform. */
package org.example.client;

import android.os.ServiceManager;

import org.example.opal.OpalInfo;

/** Prints what the interfaces of the extended SDK return on the device. */
public final class Main {
    private Main() {}

    /** Entry point, called by app_process. */
    public static void main(String[] args) {
        System.out.println(OpalInfo.getProduct("product: "));
        System.out.println("SDK: " + OpalInfo.getSdkVersion() + ", library level " + OpalInfo.LEVEL);
        System.out.println("services: " + ServiceManager.listServices().length);
        System.out.println("activity: " + (ServiceManager.getService("activity") != null));
    }
}
