// Main.java - the side of Android: create the virtual machine, start it, and talk with the vault.
package org.example.opal.vault;

import android.app.Instrumentation;
import android.os.Bundle;
import android.os.ParcelFileDescriptor;
import android.os.SystemClock;
import android.system.virtualmachine.VirtualMachine;
import android.system.virtualmachine.VirtualMachineCallback;
import android.system.virtualmachine.VirtualMachineConfig;
import android.system.virtualmachine.VirtualMachineManager;
import java.io.BufferedReader;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStream;
import java.io.InputStreamReader;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.TimeUnit;

/** Options: -e commands "put 1234;try 1111;info", -e hold SECONDS before the stop, -e delete 1. */
public class Main extends Instrumentation implements VirtualMachineCallback {
    private final StringBuilder report = new StringBuilder();
    private final CountDownLatch ready = new CountDownLatch(1), stopped = new CountDownLatch(1);
    private Bundle arguments;
    private long start;

    @Override
    public void onCreate(Bundle arguments) {
        this.arguments = arguments;
        start();  // calls onStart() in a new thread
    }

    /** Add a line to the report, with the time since run(). */
    private synchronized void say(String text) {
        report.append(String.format("%5d ms  %s%n", SystemClock.elapsedRealtime() - start, text));
    }

    @Override
    public void onStart() {
        start = SystemClock.elapsedRealtime();
        try {
            work();
        } catch (Exception e) {
            say("error: " + e);
        }
        Bundle result = new Bundle();
        result.putString(REPORT_KEY_STREAMRESULT, report.toString());
        finish(0, result);
    }

    // [snippet:work]
    /** The complete life of the machine: configure, create, run, ask, stop. */
    private void work() throws Exception {
        VirtualMachineManager manager = getTargetContext().getSystemService(VirtualMachineManager.class);
        boolean isProtected = (manager.getCapabilities() & VirtualMachineManager.CAPABILITY_PROTECTED_VM) != 0;
        VirtualMachineConfig config = new VirtualMachineConfig.Builder(getTargetContext())
                .setPayloadBinaryName("libopalvault.so")       // in lib/ of this very APK
                .setProtectedVm(isProtected)
                .setEncryptedStorageBytes(4 << 20)
                .setDebugLevel(VirtualMachineConfig.DEBUG_LEVEL_FULL)      // NONE in a product
                .setVmOutputCaptured(true)
                .build();
        if (arguments.containsKey("delete")) manager.delete("vault");
        VirtualMachine machine = manager.getOrCreate("vault", config);     // the files, no process
        machine.setCallback(getTargetContext().getMainExecutor(), this);
        start = SystemClock.elapsedRealtime();
        machine.run();
        save(machine.getConsoleOutput(), "console.txt");
        save(machine.getLogOutput(), "log.txt");
        if (!ready.await(60, TimeUnit.SECONDS)) throw new Exception("the payload is not ready");

        try (ParcelFileDescriptor socket = machine.connectVsock(7000);
                FileOutputStream out = new FileOutputStream(socket.getFileDescriptor());
                BufferedReader in = new BufferedReader(new InputStreamReader(
                        new FileInputStream(socket.getFileDescriptor())))) {
            for (String command : arguments.getString("commands", "info").split(";")) {
                out.write((command + "\n").getBytes());
                say(command + " -> " + in.readLine());
            }
        }
        Thread.sleep(1000 * Integer.parseInt(arguments.getString("hold", "0")));
        machine.stop();                                        // the same as a power cut
        stopped.await(10, TimeUnit.SECONDS);
    }
    // [/snippet]

    /** Copy an output of the machine to a file of the application. */
    private void save(InputStream in, String name) {
        new Thread(() -> {
            try (FileOutputStream out = getTargetContext().openFileOutput(name, 0)) {
                in.transferTo(out);
            } catch (java.io.IOException e) {
                // the machine has stopped
            }
        }).start();
    }

    @Override
    public void onPayloadStarted(VirtualMachine vm) {
        say("payload started");
    }

    @Override
    public void onPayloadReady(VirtualMachine vm) {
        say("payload ready");
        ready.countDown();
    }

    @Override
    public void onPayloadFinished(VirtualMachine vm, int exitCode) {
        say("payload finished, " + exitCode);
    }

    @Override
    public void onError(VirtualMachine vm, int errorCode, String message) {
        say("error " + errorCode + ": " + message);
    }

    @Override
    public void onStopped(VirtualMachine vm, int reason) {
        say("machine stopped, reason " + reason);
        stopped.countDown();
        ready.countDown();
    }
}
