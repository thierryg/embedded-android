/*
 * Main.java - list and configure Ethernet interfaces, and follow a network request.
 *
 * ethconf list                                   interfaces and their configuration
 * ethconf static IFACE ADDRESS/PREFIX GATEWAY    store a static configuration
 * ethconf dhcp IFACE                             store an automatic configuration
 * ethconf watch SECONDS [HOST PORT]              request an Ethernet network, print the callbacks,
 *                                                and read a line from a server of this network
 */
package org.example.ethconf;

import android.content.Context;
import android.net.ConnectivityManager;
import android.net.InetAddresses;
import android.net.IpConfiguration;
import android.net.LinkAddress;
import android.net.LinkProperties;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.net.NetworkRequest;
import android.net.StaticIpConfiguration;
import android.os.Handler;
import android.os.Looper;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.lang.reflect.Method;
import java.net.InetSocketAddress;
import java.net.Socket;

public final class Main {
    private static final long START = System.nanoTime();

    /** Call a method that the SDK does not show, found by its name and number of arguments. */
    private static Object call(Object target, String name, Object... args) throws Exception {
        Class<?> type = target instanceof Class ? (Class<?>) target : target.getClass();
        for (Method m : type.getMethods()) {
            if (m.getName().equals(name) && m.getParameterCount() == args.length) {
                return m.invoke(target instanceof Class ? null : target, args);
            }
        }
        throw new NoSuchMethodException(name);
    }

    /** Print a line with the time since the start. */
    private static void log(String text) {
        System.out.printf("%6d ms  %s%n", (System.nanoTime() - START) / 1000000, text);
    }

    /** Print the interfaces that EthernetService follows. */
    private static void list(Object ethernet) throws Exception {
        for (String name : (String[]) call(ethernet, "getAvailableInterfaces")) {
            IpConfiguration c = (IpConfiguration) call(ethernet, "getConfiguration", name);
            StaticIpConfiguration s = c.getStaticIpConfiguration();
            System.out.println(name + ": " + (s == null ? "DHCP" : "static " + s.getIpAddress()
                    + " gateway " + s.getGateway() + " dns " + s.getDnsServers()));
        }
    }

    // [snippet:static]
    /** Store a configuration. It survives a reboot, and applies at once if the network is up. */
    private static void configure(Object ethernet, String iface, String address, String gateway)
            throws Exception {
        IpConfiguration.Builder config = new IpConfiguration.Builder();
        if (address != null) {
            config.setStaticIpConfiguration(new StaticIpConfiguration.Builder()
                    .setIpAddress(new LinkAddress(address))
                    .setGateway(InetAddresses.parseNumericAddress(gateway))
                    .setDnsServers(java.util.List.of(InetAddresses.parseNumericAddress(gateway)))
                    .build());
        }
        call(ethernet, "setConfiguration", iface, config.build());
    }
    // [/snippet]

    /** Read a line from a server, through one network and not through the default one. */
    private static void readLine(Network network, String host, int port) {
        try (Socket socket = network.getSocketFactory().createSocket()) {
            socket.connect(new InetSocketAddress(host, port), 2000);
            log("the server says: " + new BufferedReader(
                    new InputStreamReader(socket.getInputStream())).readLine());
        } catch (Exception e) {
            log("connection failed: " + e);
        }
    }

    // [snippet:request]
    /** Ask for a network of type Ethernet during some seconds. */
    private static void watch(Context context, int seconds, String host, int port) {
        ConnectivityManager cm = context.getSystemService(ConnectivityManager.class);
        NetworkRequest request = new NetworkRequest.Builder()
                .addTransportType(NetworkCapabilities.TRANSPORT_ETHERNET).build();
        ConnectivityManager.NetworkCallback callback =
                new ConnectivityManager.NetworkCallback() {
            @Override public void onAvailable(Network network) {
                log("available: network " + network);
                if (host != null) new Thread(() -> readLine(network, host, port)).start();
            }
            @Override public void onCapabilitiesChanged(Network n, NetworkCapabilities c) {
                log("capabilities: internet "
                        + c.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                        + ", validated "
                        + c.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED));
            }
            @Override public void onLinkPropertiesChanged(Network n, LinkProperties p) {
                log("link: " + p.getInterfaceName() + " " + p.getLinkAddresses()
                        + " dns " + p.getDnsServers());
            }
            @Override public void onLosing(Network n, int left) {
                log("losing in " + left + " ms");
            }
            @Override public void onLost(Network network) { log("lost: network " + network); }
        };
        cm.requestNetwork(request, callback);
        // [/snippet]
        log("requested; the default network is " + cm.getActiveNetwork());
        new Handler(Looper.getMainLooper()).postDelayed(() -> {
            log("the default network is " + cm.getActiveNetwork());
            cm.unregisterNetworkCallback(callback);
            System.exit(0);
        }, seconds * 1000L);
        Looper.loop();
    }

    /** Create a Context without an application, then run the command. */
    public static void main(String[] args) throws Exception {
        String command = args.length > 0 ? args[0] : "";
        Looper.prepareMainLooper();
        Object thread = call(Class.forName("android.app.ActivityThread"), "systemMain");
        Context context = (Context) call(thread, "getSystemContext");
        Object ethernet = context.getSystemService("ethernet");

        if (command.equals("list")) {
            list(ethernet);
        } else if (command.equals("static") && args.length == 4) {
            configure(ethernet, args[1], args[2], args[3]);
        } else if (command.equals("dhcp") && args.length == 2) {
            configure(ethernet, args[1], null, null);
        } else if (command.equals("watch") && args.length >= 2) {
            watch(context, Integer.parseInt(args[1]), args.length > 3 ? args[2] : null,
                    args.length > 3 ? Integer.parseInt(args[3]) : 0);
        } else {
            System.err.println("usage: ethconf list | static IFACE ADDRESS/PREFIX GATEWAY | "
                    + "dhcp IFACE | watch SECONDS [HOST PORT]");
            System.exit(2);
        }
        System.exit(0);
    }
}
