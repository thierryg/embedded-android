/*
 * MeterClient.java - the client of "opal.meter" in Java, started without an application:
 *
 *   CLASSPATH=/data/local/tmp/opalmeter.apk app_process / org.example.opal.MeterClient [N]
 *
 * It calls the service, receives an error as an exception, gives a callback object, reads a
 * file descriptor, measures N calls (default 2000), and is told when the service dies.
 */
package org.example.opal;

import android.os.IBinder;
import android.os.ParcelFileDescriptor;
import android.os.ServiceSpecificException;

import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.util.Arrays;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

public final class MeterClient {
    /** Entry point, called by app_process. */
    public static void main(String[] args) throws Exception {
        int n = args.length > 0 ? Integer.parseInt(args[0]) : 2000;
        // [snippet:call]
        // ServiceManager is not in the SDK: an application uses Context.getSystemService().
        IBinder binder = (IBinder) Class.forName("android.os.ServiceManager")
                .getMethod("getService", String.class).invoke(null, "opal.meter");
        IMeter meter = IMeter.Stub.asInterface(binder); // a Proxy: the service is remote
        if (meter == null) {
            System.out.println("opal.meter: no such service, or not allowed");
            System.exit(1);
        }
        print(meter.read(1));
        try {
            meter.read(9);
        } catch (ServiceSpecificException e) {
            System.out.println("read(9): error " + e.errorCode + ", " + e.getMessage());
        }
        // [/snippet]
        watch(meter);
        try (ParcelFileDescriptor fd = meter.openLog();
                BufferedReader log = new BufferedReader(new InputStreamReader(
                        new ParcelFileDescriptor.AutoCloseInputStream(fd)))) {
            System.out.println("first line of the log: " + log.readLine());
        }
        bench(meter, n);
        waitForDeath(binder);
        System.exit(0);
    }

    /** Give a callback to the service, and wait for 3 samples. */
    private static void watch(IMeter meter) throws Exception {
        // [snippet:callback]
        CountDownLatch samples = new CountDownLatch(3);
        meter.subscribe(new ISampleListener.Stub() {
            @Override
            public void onSample(Sample sample) { // on a thread of the pool, not on the main one
                System.out.println("onSample on thread " + Thread.currentThread().getName()
                        .replaceAll("[0-9]+_", "PID_"));
                samples.countDown();
            }
        }, 20, 3);
        System.out.println(samples.await(5, TimeUnit.SECONDS) ? "3 samples" : "timeout");
        // [/snippet]
    }

    /** Print the median time of a call. */
    private static void bench(IMeter meter, int n) throws Exception {
        byte[] data = new byte[4];
        long[] times = new long[n];
        for (int i = -200; i < n; i++) { // the first 200 calls are not measured
            long start = System.nanoTime();
            meter.echo(data);
            if (i >= 0) times[i] = System.nanoTime() - start;
        }
        Arrays.sort(times);
        System.out.printf("echo 4 bytes from Java: median %.1f us%n", times[n / 2] / 1000.0);
    }

    /** Wait until the process of the service dies. */
    private static void waitForDeath(IBinder binder) throws Exception {
        CountDownLatch dead = new CountDownLatch(1);
        binder.linkToDeath(dead::countDown, 0);
        System.out.println("waiting for the death of opal.meter");
        System.out.println(dead.await(20, TimeUnit.SECONDS) ? "binderDied()" : "timeout");
    }

    /** Print a sample. */
    private static void print(Sample s) {
        System.out.println("channel " + s.channel + ", value " + s.value + ", unit " + s.unit);
    }

    private MeterClient() {}
}
