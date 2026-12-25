// IGreeting.aidl - the library seen from another process.
package org.example.greeting;

interface IGreeting {
    /** The version that runs in the service. */
    int version();
    /** The service of the library. */
    String hello(String name);
    /** The process and the file that contain the code. */
    String where();
}
