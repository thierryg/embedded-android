# Connectivity {#ch-connectivity}

A device can have Wi-Fi, a modem, an Ethernet port, and a VPN at the same time, and an application should not care. This chapter explains who chooses the network of each socket, how the choice reaches the kernel, and where the firewall and the counters are. The second half goes through the technologies: Ethernet for embedded products, Wi-Fi, Bluetooth, NFC, UWB, and Thread.

## A network is an object {#sec-net-model}

A classic Linux system has interfaces and one routing table. If two interfaces have a default route, one of them wins for everybody. Android replaces this with [networks]{.idx key="network!object"}. A *network* has a number (the *netId*), an interface, addresses, routes, DNS servers (`LinkProperties`), and a list of qualities (`NetworkCapabilities`: transport, metered or not, gives access to the Internet...). Several networks are active at once, and each socket belongs to one of them.

Applications do not ask for Wi-Fi. They describe what they need in a [`NetworkRequest`]{.idx key="NetworkRequest"}, and receive events about the network that satisfies it. The dump shows the three kinds of parties:

```
$ dumpsys connectivity
NetworkProviders for:
  1: EthernetNetworkFactory
  2: ThreadNetwork
  5: VpnNetworkProvider:0
  6: TelephonyNetworkProvider
  7: WifiNetworkFactory
Active default network: 100
Current Networks:
  NetworkAgentInfo{network{100} ... ni{MOBILE[LTE] CONNECTED ...}
    Score(Policies : TRANSPORT_PRIMARY&EVER_EVALUATED&EVER_VALIDATED&IS_VALIDATED ...)
    created 16857 firstValidated 17175 ...
    lp{{InterfaceName: buried_eth0 LinkAddresses: [ 192.168.97.2/30 ] ...}}
    nc{[ Transports: CELLULAR Capabilities: IA&INTERNET&NOT_RESTRICTED&TRUSTED&... ]}
    Requests: REQUEST:18 LISTEN:14 BACKGROUND_REQUEST:1 total:33
```

- A *provider* is a component that can create networks of one type. It registers *offers*: "I could give a network with these capabilities".
- A *network agent* represents one connected network: here number 100, created 16.9 s after the boot, and validated 0.3 s later.
- The *requests*, 33 on this network. A request of type `REQUEST` keeps the network alive. A `LISTEN` only observes.

[`ConnectivityService`]{.idx key="ConnectivityService"} is between them. It runs in `system_server`, but its code comes from the APEX `com.android.tethering` (`packages/modules/Connectivity`), which Google updates. Many components that were part of the platform have moved to this module: `netd` keeps the routes and the interfaces, the module has the rest.

![Processes of the connectivity](figures/ch36-processes.pdf){#fig-net-processes width=100%}

### Choosing the best network {#sec-net-ranking}

For each request, `NetworkRanker.getBestNetworkByPolicy()` compares the networks that satisfy it. There is no numeric score any more. The function applies criteria one after the other, and removes at each step the networks that do not fulfill one if another does:

1. a VPN that applies to the caller;
2. a network that the user selected and accepted without validation;
3. a *validated* network;
4. a network that is not about to leave (weak Wi-Fi signal);
5. the main subscription, for a device with two SIM cards;
6. the transport: Ethernet, then Wi-Fi, Bluetooth, cellular;
7. the network in use, to avoid useless changes.

The network that wins for the request "any Internet access", which every application has implicitly, is the [default network]{.idx key="network!default"}. Turn Wi-Fi on, and the dump shows the change:

```
$ cmd wifi set-wifi-enabled enabled ; cmd wifi connect-network VirtWifi open
$ dumpsys connectivity | grep -E 'Active default|NetworkAgentInfo'
Active default network: 106
  NetworkAgentInfo{network{100} ... ni{MOBILE[LTE] CONNECTED ...} ... lingering ...
  NetworkAgentInfo{network{106} ... ni{WIFI CONNECTED ...}
    Score(Policies : TRANSPORT_PRIMARY&...&IS_UNMETERED&EVER_USER_SELECTED&...IS_VALIDATED)
```

The LTE network is still there, marked [lingering]{.idx key="network!lingering"}. No request needs it any more, but the connections that use it get 30 seconds to finish. The new connections use Wi-Fi. This is why a download continues when a phone leaves the house: applications see `onLosing()`, then `onLost()`, and open again on the new default network.

### Validation {#sec-net-validation}

An access point that answers is not an Internet access. For each network with the capability `INTERNET`, `NetworkMonitor` (module `NetworkStack`, in its own process with little privilege) resolves a name, then sends two probes at the same time, HTTP and HTTPS, to URLs that must answer with the code 204 [@net-stack-doc]. A redirection means a [captive portal]{.idx key="captive portal"}. No answer means that the network stays unvalidated and loses against any validated one.

The default URLs are on servers of Google (`connectivitycheck.gstatic.com`). On a product that works in a closed network, or in a country where these servers are not reachable, the device then shows "no Internet", and may prefer the modem. The overlay resources `config_captive_portal_http_url` and `config_captive_portal_https_url` of the package NetworkStack replace the URLs with yours.

The same process does the other work that parses packets from unknown machines: [`IpClient`]{.idx key="IpClient"} runs the DHCP client, watches the IPv6 router advertisements, checks that the gateway answers, and compiles a small filter (APF) that the Wi-Fi chip executes to drop useless multicast packets while the processor sleeps.

::: {.history title="From the 2014 course"}
The slides show `NetworkManagementService` in `system_server` that sends text commands to `netd` through a socket, and `netd` that runs `iptables`, `ip`, and `dnsmasq`. The service still exists for a few callers. The daemon is reached through Binder (`INetd`, a stable AIDL interface), most of the policy has moved to an updatable module, and the rules of `iptables` have become BPF programs. The slides also list the libraries of each subsystem (`wpa_supplicant`, BlueZ through D-Bus): the first is still there, the second was replaced in Android 4.2 by the stack of this chapter.
:::

## From the choice to the kernel {#sec-net-kernel}

### The mark of a socket {#sec-net-fwmark}

The netId travels in the *fwmark*, a 32-bit number that Linux attaches to each socket and packet, and that the routing rules can test. The format is in `system/netd/include/Fwmark.h`:

| Bits | Field | Meaning |
|---|---|---|
| 0-15 | `netId` | the network |
| 16 | `explicitlySelected` | the application chose it (`Network.bindSocket()`) |
| 17 | `protectedFromVpn` | socket of the VPN application itself |
| 18-19 | `permission` | right to use restricted networks |
| 29-30 | `vendor` | free for the vendor |

: The fwmark of Android {#tbl-net-fwmark}

An application cannot set the mark: this needs a capability. The C library does it through [`netd`]{.idx key="netd"}. `connect()` of bionic first passes the descriptor of the socket to `/dev/socket/fwmarkd`; `netd` checks the UID, writes the number of the default network of this user, and gives control back. Then the kernel follows the rules that `netd` wrote (`RouteController.cpp`), one routing table per interface:

```
# ip rule
0:      from all lookup local
16000:  from all fwmark 0x10064/0x1ffff iif lo lookup buried_eth0
17000:  from all iif lo oif buried_eth0 lookup buried_eth0
20000:  from all fwmark 0x0/0x10000 lookup local_network
23000:  from all fwmark 0x64/0x1ffff iif lo lookup buried_eth0
31000:  from all fwmark 0x0/0xffff iif lo lookup buried_eth0
32000:  from all unreachable
```

`0x64` is 100, our network. The rule 16000 is for the explicit choice, 23000 for the implicit one, 31000 for sockets without a mark. The main table is not used at all, and the last rule rejects everything else. This is the first surprise of a developer who comes from another Linux: `ip route` prints nothing useful, and a daemon that adds a route to the main table has no effect. Use `ip route show table all` and `ip rule`, and create networks through the framework.

### DNS {#sec-net-dns}

There is no `/etc/resolv.conf`: it cannot describe one list of servers per network. `getaddrinfo()` of bionic writes the question to the socket [`dnsproxyd`]{.idx key="DNS!dnsproxyd"}. It is served by a library that `netd` loads from the APEX `com.android.resolv`. The library knows the network of the caller, keeps one cache per network, and sends the question with the right mark.

```
$ dumpsys dnsresolver
NetId: 100
  DNS servers: # IP (total, successes, errors, timeouts, internal errors, RTT avg, ...)
    8.8.8.8 (4, 4, 0, 0, 0, 9ms, 3340s)
  Private DNS mode: OPPORTUNISTIC
  DoT configuration (1 entries)
    8.8.8.8 name{} status{success}
  DoH configuration (1 entries)
    8.8.8.8:443 url{https://dns.google/dns-query} status{success}
```

In the mode *opportunistic* the resolver tries encrypted DNS with the servers that the network gave, over TLS (DoT) or HTTP/3 (DoH), and falls back to UDP. The user can also give a host name: then encryption is mandatory. A program linked statically against another C library, or one that sends its own UDP packets to port 53, bypasses this service, and does not follow the default network.

### VPN {#sec-net-vpn}

A [VPN]{.idx key="VPN"} is an application that extends `VpnService`. The system creates a TUN interface and gives its descriptor to the application, which reads the IP packets, encrypts them, and sends them in its own socket. The VPN is one more network, whose capabilities contain a range of UIDs; the rules of priority 11000 to 14000 send the traffic of these UIDs to its table. The socket of the VPN application itself must leave through the real network: `protect()` sets bit 17. With the option *block connections without VPN*, the BPF firewall below refuses, for these UIDs, packets that come from another interface. With an `Ikev2VpnProfile`, no traffic passes through an application: the module `com.android.ipsec` negotiates the keys, and the kernel encrypts (XFRM).

## Firewall and counters in BPF {#sec-net-bpf}

A phone decides many times per hour which applications may use the network: battery saver, Doze, background restrictions, data saver, permissions. With `iptables`, each change rewrites a chain, and each packet goes through a list of rules that grows with the number of applications. Android now keeps the decisions in [BPF maps]{.idx key="BPF!maps"}, tables in kernel memory. The framework writes the maps, and small programs attached to the sockets read them for each packet [@net-ebpf-doc].

![A packet from the application to the interface](figures/ch36-packet.pdf){#fig-net-packet width=100%}

The programs are in `packages/modules/Connectivity/bpf/progs`. At boot, `init` starts the loader (`NetBpfLoad.cpp`, in the APEX), which loads the objects compiled for this module, then waits for the property `bpf.progs_loaded`. The other programs of the platform and of the vendor (CPU time, GPU memory) are in `/system/etc/bpf` and `/vendor/etc/bpf`. A source file contains several versions of the same program, for different kernels, and the loader keeps the one that matches. If a program does not load, for example because a vendor kernel lacks an option, the loader fails and the device reboots.

```
# bpftool cgroup show /sys/fs/cgroup
ID       AttachType                  Name
26       cgroup_inet_ingress         ingress_stats_6
27       cgroup_inet_egress          egress_stats_6_
33       cgroup_inet_sock_create     cgroupsock_inet
35       cgroup_inet4_bind           bind4_inet4_bin
...
```

`netd` attaches them to the root cgroup, so that they apply to every process. The one that refuses to create a socket is an answer to an old question: how is the permission [`INTERNET`]{.idx key="permission!INTERNET"} enforced? It was a supplementary group of the process (`inet`, 3003) and a private patch of the kernel. Now the program looks the UID up in a map and returns "no", on any kernel.

### Reading the maps {#sec-net-maps}

The example `36-bpf-maps` reads the maps of the running system with the system call `bpf(2)`, without any library. A map is opened by its name in the file system `/sys/fs/bpf`, then read by key:

```{.c include="36-bpf-maps/netmaps.c" snippet="syscall"}
```

The counters come first. Every packet adds to a row that depends on the UID, the interface, and an optional tag (`TrafficStats.setThreadStatsTag()`):

```
# netmaps uids | sort -k4 -n -r | head -4
0                   95010    951998562      95172    952010270
1000                  137        75893        138        32744
1051                  112        64700        130        35836
2000                   22         1726         36         3494
```

UID 0 has almost a gigabyte, on the loopback interface: it is the proxy that carries `adb` into the virtual device. `NetworkStatsService` reads the detailed map (`stats_map_A` or `stats_map_B`: a switch lets it read one while the kernel fills the other), adds the numbers to its files, and gives them to the screen "data usage". The command `dumpsys netstats` shows the result.

The firewall has two parts: a word with the active chains, and a word per UID. A chain is either a deny list (blocked if the bit of the UID is set) or an allow list (blocked if it is not). The kernel evaluates all of them with one expression (`netd.h`):

```c
#define DROP_IF_SET (STANDBY_MATCH | OEM_DENY_1_MATCH | OEM_DENY_2_MATCH | OEM_DENY_3_MATCH)
#define DROP_IF_UNSET (DOZABLE_MATCH | POWERSAVE_MATCH | RESTRICTED_MATCH \
                        | LOW_POWER_STANDBY_MATCH | BACKGROUND_MATCH)

static inline bool isBlockedByUidRules(BpfConfig enabledRules, uint32_t uidRules) {
    return enabledRules & (DROP_IF_SET | DROP_IF_UNSET) & (uidRules ^ DROP_IF_UNSET);
}
```

On an idle device the chain [`BACKGROUND`]{.idx key="firewall!chains"} is active: an application that is neither visible nor allowed by a job has no network. The test of the example sends real packets with the UID of two applications, and changes the rules with the commands of the service:

```
$ cmd connectivity set-background-networking-enabled-for-uid 10069 true
# netmaps rules 10069
active chains: BACKGROUND
uid 10069    BACKGROUND
$ cmd connectivity set-chain3-enabled true
$ cmd connectivity set-package-networking-enabled false com.android.calendar
# netmaps rules 10069
active chains: OEM_DENY_3 BACKGROUND
uid 10069    OEM_DENY_3
```

The three chains `OEM_DENY` have no user in AOSP. A system component of a product can use them, with the method `setUidFirewallRule()` of `ConnectivityManager` (an API for modules, permission `NETWORK_SETTINGS`), for example to cut every application except its own when the device is on a satellite link.

Some rules remain in `iptables`, for *metered* networks. For each interface whose traffic costs money, `netd` adds a chain that rejects the UIDs of a deny list, then passes an allow list. This is the implementation of [Data Saver]{.idx key="Data Saver"} [@net-datasaver-doc]: `cmd netpolicy set restrict-background true` turns it on, and the applications that the user exempted are in the allow list. The tests of the lists are BPF programs too:

```
# iptables -S bw_penalty_box ; iptables -S bw_happy_box
-A bw_penalty_box -m bpf --object-pinned .../prog_netd_skfilter_denylist_xtbpf -j REJECT ...
-A bw_happy_box -m bpf --object-pinned .../prog_netd_skfilter_allowlist_xtbpf -j RETURN
```

### The local network permission {#sec-net-lnp}

Any application with the permission `INTERNET` could scan the home network, find the printer and the television, and use the list as a fingerprint of the family. Android 17 closes this. An application that targets API level 37 needs the runtime permission [`ACCESS_LOCAL_NETWORK`]{.idx key="permission!ACCESS\_LOCAL\_NETWORK"} to exchange packets with a [local address]{.idx key="local network permission"} [@net-lnp-doc]. Older applications with `INTERNET` receive it implicitly.

The filter is in the same egress and ingress programs. `ConnectivityService` computes the local prefixes of each network that has a gateway, and writes them in a map whose lookup finds the longest prefix:

```
# netmaps lan
buried_eth0  192.168.97.0/30 needs ACCESS_LOCAL_NETWORK
buried_eth0  224.0.0.0/4 needs ACCESS_LOCAL_NETWORK
buried_eth0  255.255.255.255/32 needs ACCESS_LOCAL_NETWORK
buried_eth0  ff00::/8 needs ACCESS_LOCAL_NETWORK
# netmaps perms 10069 ; netmaps perms 10070
uid 10069: ACCESS_LOCAL_NETWORK
uid 10070: none
```

A `ping` of the gateway passes for the calendar (10069) and fails for the camera application (10070, which targets this release), while both reach 8.8.8.8. The DNS server is an exception, on port 53, or many home networks would stop working.

For an embedded product this is a source of regressions. An application that talks to a controller at 192.168.0.20 works until the day someone raises its target SDK. Then `connect()` ends with a timeout and UDP with `EPERM`, and nothing is in the log. System UIDs (below 10000) are not concerned. A preinstalled application can receive the permission by default ([chapter 38](#ch-customizing)). Others must ask the user, or let the system do the discovery: `NsdManager` can show a picker, and the chosen device becomes reachable without the permission.

## Ethernet on a product {#sec-net-ethernet}

Many embedded devices have an Ethernet port, and no user to configure it. The service [`EthernetService`]{.idx key="Ethernet"} (in the same APEX, `service-t`) follows every interface whose name matches an expression, by default `(eth|usb)\d+`. If the driver calls the port `end0` or `lan1`, as recent kernels do with some SoCs, nothing happens: this is the first thing to check. The overlay is a resource of the package `com.android.connectivity.resources`:

```xml
<resources>
    <string name="config_ethernet_iface_regex">(eth|end)\\d+</string>
    <string-array name="config_ethernet_interfaces">
        <item>end0;12,13,14,15;ip=192.168.0.10/24 gateway=192.168.0.1 dns=192.168.0.1</item>
    </string-array>
</resources>
```

An item contains the interface (or its MAC address), the numbers of its capabilities (12 is `INTERNET`, 13 `NOT_RESTRICTED`...), an optional static configuration, and an optional transport. The overlay of Cuttlefish (`device/google/cuttlefish/shared/overlays/connectivity`) is a good model. It declares `eth1` *without* the capability 13, because this port belongs to a test tool: the network is *restricted*, and an application without the right permission cannot see it.

::: {.note title="A port for a machine"}
A device often has one port to the company network and one to a machine that has no Internet access. Declare the second without `INTERNET` (12). It is not probed, never becomes the default network, and stays connected. The application that drives the machine asks for a network with the transport Ethernet and without this capability, and binds its sockets to it.
:::

### Changing the configuration at run time {#sec-net-ethconf}

The user interface of AOSP for a static address is minimal, and products write their own. The class `EthernetManager` is a system API. `updateConfiguration()` needs the permission `MANAGE_ETHERNET_NETWORKS`, and the older `setConfiguration()`, hidden, needs `NETWORK_STACK`. The example `36-ethernet` is a command written in Java and started by `app_process` ([chapter 27](#ch-art)) with the UID `system`:

```{.java include="36-ethernet/src/org/example/ethconf/Main.java" snippet="static"}
```

There is no spare port on the virtual device, so the test makes one. `cable.sh` creates a pair of virtual interfaces. One end is called `eth9` and stays in the system. The other goes to a new network namespace, which plays the machine at the end of the cable, with an address and a small server. The service sees `eth9` appear and follows it. The second function of the program asks for the network:

```{.java include="36-ethernet/src/org/example/ethconf/Main.java" snippet="request"}
```

```
# ethconf static eth9 10.9.0.2/24 10.9.0.1
# ethconf list
eth1: DHCP
eth9: static 10.9.0.2/24 gateway /10.9.0.1 dns [/10.9.0.1]
# ethconf watch 9 10.9.0.1 7777
   141 ms  available: network 104
   143 ms  capabilities: internet true, validated false
   144 ms  link: eth9 [fe80::b5ef:317:2ede:3607/64, 10.9.0.2/24] dns [/10.9.0.1]
   146 ms  requested; the default network is 100
   166 ms  the server says: hello from the other end
  3795 ms  lost: network 104
  9150 ms  the default network is 100
```

Everything of this chapter is in these lines. The network 104 did not exist before the request: the factory had made an offer, the request made it start, `IpClient` configured the address, `netd` created the table `eth9` and the rules for the mark `0x68`. The probe failed, so the network is not validated and the default network did not change. A socket created by the factory of the network carries the explicit mark and reaches the server. When the other end goes down, the network is lost. The configuration is kept in `/data/misc/apexdata/com.android.tethering/misc/ethernet/ipconfig.txt`.

```{.seq caption="A request that starts a network" #fig-net-request}
participants: Application, Connectivity, Ethernet, IpClient, netd
Ethernet -> Connectivity: offer(ETHERNET, INTERNET)
Application -> Connectivity: requestNetwork()
Connectivity -> Ethernet: onNetworkNeeded
Ethernet -> IpClient: start (static or DHCP)
IpClient --> Ethernet: onProvisioningSuccess
Ethernet -> Connectivity: agent connected
Connectivity -> netd: network 104, interface, routes, DNS
Connectivity --> Application: onAvailable(104)
Connectivity: probes: not validated
```

[Tethering]{.idx key="tethering"} is the opposite role: the device serves the network. The service runs in the process of the network stack. It configures the *downstream* interface (USB, Wi-Fi access point, Ethernet, Bluetooth), runs its own DHCP server, and asks `netd` for forwarding and NAT. Established flows are then forwarded by BPF programs attached to the interfaces (`offload.c`), without the rest of the network stack, or by the hardware if the vendor implements the HAL `tetheroffload` [@net-offload-doc].

## Wi-Fi {#sec-net-wifi}

The framework part of Wi-Fi is an APEX (`com.android.wifi`), and runs in `system_server`. It speaks to four parties:

| Party | Interface | Role |
|---|---|---|
| Vendor HAL | AIDL `android.hardware.wifi.IWifi` | start the chip, create interfaces, link statistics, ranging, offloads |
| `wpa_supplicant` | AIDL `ISupplicant` | association, keys, WPA3, Wi-Fi Direct |
| `hostapd` | AIDL `IHostapd` | access point |
| Kernel | nl80211 | scans, information about the radio |

: What WifiService uses {#tbl-net-wifi}

Scans went through a small daemon, `wificond`. In Android 17 it is optional. The module contains the same functions in Java (`Nl80211Native`), and uses them if `config_wificondMigrationEnabled` is set or if `wificond` does not run. It does not run on our device. The same movement exists for the supplicant: the APEX has its own `wpa_supplicant_mainline`, used today for some features only; the one that does the association comes from the vendor. `wpa_supplicant` starts when Wi-Fi is turned on:

```
# ps -A -o USER,PID,LABEL,ARGS | grep suppl
wifi  17315 u:r:hal_wifi_supplicant_default:s0 wpa_supplicant -O/data/vendor/wifi/wpa/sockets ...
$ cmd wifi list-scan-results
    BSSID              Frequency      RSSI     Age(sec)     SSID          Flags
  XX:XX:XX:XX:XX:XX       5180         -1        6.608    VirtWifi2     [WPA2-PSK-CCMP-128]...
  XX:XX:XX:XX:XX:XX       5180         -1        6.608    VirtWifi      [ESS]
```

For a new product, most of the work is in the vendor part: a mainline driver with `cfg80211`, the firmware, `wpa_supplicant` built with the private library of the chip (`BOARD_WPA_SUPPLICANT_PRIVATE_LIB`), a HAL. `hardware/interfaces/wifi/aidl/default` contains a HAL that calls a library of the chip vendor (`libwifi-hal`). With a driver of the mainline kernel and a library that answers "not supported", scans, association, and the access point can work; the statistics, the offloads, and the ranging do not. Cuttlefish does this with the driver `mac80211_hwsim`, whose packets go to an emulated medium on the host.

Useful commands: `cmd wifi help` lists more than a hundred, among which `status`, `connect-network`, `start-softap`, and `force-country-code`. The channels and the power depend on the country code. A device without a SIM card and without a configured code (`ro.boot.wificountrycode`) stays in the most restrictive mode, without most of the 5 GHz band.

### Wi-Fi Direct {#sec-net-p2p}

[Wi-Fi Direct]{.idx key="Wi-Fi Direct"} (P2P) connects devices without an access point: one of them becomes the access point. It is what a camera, a printer, or a machine without a network uses to talk to a tablet.
`WifiP2pServiceImpl` is a second state machine, beside the one of the normal Wi-Fi, and speaks to the same `wpa_supplicant`:

```{.seq caption="Two devices make a group" #fig-net-p2p}
participants: Tablet, Machine
Tablet -> Machine: probe requests: discoverPeers(), 120 s at most
Machine -> Tablet: name, type of device
Tablet -> Machine: negotiation: who is the group owner? (intent 0 to 15)
Machine: group owner: network "DIRECT-xy-...", WPA key
Tablet -> Machine: association, four-way handshake
Tablet -> Machine: DHCP: the group owner gives the address
Tablet -> Machine: TCP to the address of the group owner
```

- Each side gives an *intent*, from 0 to 15; the highest becomes the [group owner]{.idx key="Wi-Fi Direct!group owner"}. The default value of the platform is 6. A machine that must always play this role calls `createGroup()` and does not negotiate.
- The group owner runs the same code as the tethering, `IpServer`, with a DHCP server. Its address is chosen at run time. Many programs suppose `192.168.49.1`, the fixed address of the old versions: read `groupOwnerAddress` in `WifiP2pInfo`, or
  set `config_tether_enable_legacy_wifi_p2p_dedicated_ip` in an overlay of the product.
- The application needs `NEARBY_WIFI_DEVICES` since the API level 33 (before, the position), and receives the changes as broadcasts.
- A device without support for Wi-Fi Direct can join a group: for it, `DIRECT-xy-...` is an ordinary network, with a password.

The interface is created when it is needed, and removed after 150 seconds without use. Whether the station and the group can work at the same time, and on which channels, depends on the driver: `iw list` prints the valid combinations.

## Bluetooth {#sec-net-bluetooth}

The [Bluetooth]{.idx key="Bluetooth"} stack of Android is a program of its own. It is not BlueZ, and the `hci0` interface of Linux is normally not used. The whole stack is in the APEX `com.android.bt`: the class `BluetoothManagerService` in `system_server` decides when to start it, and everything else is in one process, `com.android.bluetooth`, with the UID `bluetooth`:

```{.stack caption="The Bluetooth stack" #fig-net-bluetooth}
Applications [blue]: BluetoothAdapter, BluetoothGatt, BluetoothHeadset...
Services in Java [green]: AdapterService | GattService | A2dpService, HeadsetService, LeAudioService...
Profiles in C++ [green]: btif (JNI, state machines) | bta | stack (L2CAP, SDP, GATT, SMP)
Core [green]: gd: HCI layer, ACL manager, controller, snoop log | rust
-- AIDL android.hardware.bluetooth.IBluetoothHci: packets in both directions --
HAL and controller [orange]: UART (H4) or USB transport, firmware download | radio
```

The older layers come from a commercial stack that Broadcom gave to Android, later called Fluoride. The directory `system/gd` (*Gabeldorsche*) replaces them from the bottom, with the packets described in a language and the parsers generated from it; new parts are in Rust. The interface with the vendor is simple, four kinds of HCI packets in each direction, which explains why a port is usually short: the HAL opens the UART, sends the firmware, and copies bytes. The reference service (`hardware/interfaces/bluetooth/aidl/default`) can also use a kernel driver, through the management socket of BlueZ. The audio does not pass here: the samples of A2DP go to the audio HAL ([chapter 41](#ch-audio)), or directly to the chip.

The best tool is the [snoop log]{.idx key="Bluetooth!snoop log"}, a copy of all HCI packets. `setprop persist.bluetooth.btsnooplogmode full` and a restart of Bluetooth produce `/data/misc/bluetooth/logs/btsnoop_hci.log`, which Wireshark opens. The default mode on this build, `filtered`, removes the contents of the user. `dumpsys bluetooth_manager` gives the state, and Cuttlefish has a virtual controller on the host (`rootcanal`), to which several virtual devices can connect.

### The profiles {#sec-net-bt-profiles}

A Bluetooth *profile* defines one use: which protocols, in which order, and which role for each side. In the process `com.android.bluetooth`, almost every profile is a service with its own directory (`android/app/src/com/android/bluetooth/`):

| Use | Profile | Directory | Below it |
|:-------------------------|:--------------------------|:------------------------|:--------------------------------|
| Music | A2DP; AVRCP for the buttons | `a2dp`, `a2dpsink`, `avrcp`, `avrcpcontroller` | AVDTP and AVCTP, on L2CAP |
| Calls | HFP | `hfp`, `hfpclient` | RFCOMM for the commands, SCO for the voice |
| Music and calls on Bluetooth LE | LE Audio (BAP) | `le_audio`, `csip`, `vc`, `mcp`, `tbs` | GATT for the control, isochronous channels for the sound |
| Hearing aids | ASHA, HAP | `hearingaid`, `hap` | L2CAP channels on LE; LE Audio |
| Keyboard, mouse | HID | `hid` | L2CAP, or GATT |
| Files, contacts, messages | OPP, PBAP, MAP | `opp`, `pbap`, `pbapclient`, `map`, `mapclient` | OBEX, on RFCOMM or L2CAP |
| Network | PAN | `pan` | BNEP, on L2CAP |
| Your own protocol | none | `gatt`; sockets | GATT, RFCOMM, or an L2CAP channel |

: Profiles of the Bluetooth module {#tbl-net-bt-profiles}

Many profiles have two roles, in two directories: a phone is the *source* of the music, a car or a speaker is the *sink*. The product chooses with properties, for example `bluetooth.profile.a2dp.source.enabled` and `bluetooth.profile.hfp.hf.enabled`. A profile that
is not enabled does not exist for the applications. For a machine with a serial port over radio, two choices are simple: RFCOMM, the emulation of a serial line, or GATT, which every phone can use, iPhones included.

::: {.history title="From the 2014 course"}
Most diagrams of the course showed BlueZ: `bluetoothd`, reached through D-Bus, the protocols in the kernel, and `hciattach` to give the UART to it. Android 4.2 replaced all of it in 2012 by Bluedroid, in user space. If you port an old driver,
the consequence is still visible: the kernel does not need its Bluetooth protocols, only a way to reach the controller.
:::

## NFC, UWB, and Thread {#sec-net-others}

These three radios have the same structure: a module of the platform that contains the protocol, and a HAL that carries messages without understanding them.

**NFC.** The process `com.android.nfc` (APEX `com.android.nfcservices`) contains the library `libnfc-nci`, which implements NCI, the standard protocol of the controllers. The HAL `INfc` has `open()`, `write()`, and a callback with the data. The [NFC]{.idx key="NFC"} service dispatches the tags to the applications, and lets one of them emulate a card (HCE). The host tool `casimir` simulates a reader for Cuttlefish.

**UWB.** [Ultra-wideband]{.idx key="UWB"} measures the distance between two devices to a few centimeters, for digital keys. The service runs in `system_server`, the protocol is UCI [@net-uwb-doc], the parser is in Rust, and the HAL `IUwb` is again a pipe. An application rather uses the class `RangingManager`, which chooses between UWB, Bluetooth channel sounding, and Wi-Fi.

**Thread.** [Thread]{.idx key="Thread (network)"} is a mesh network for low-power home devices, on IEEE 802.15.4, and the basis of Matter. The daemon `ot-daemon` is OpenThread compiled for Android, part of the Connectivity module; the HAL `IThreadChip` transports the *spinel* protocol to the radio. The class `ThreadNetworkControllerService` creates a TUN interface (`thread-wpan`) and presents the mesh as a network of type `THREAD`. With an infrastructure link, the device is a border router: `cmd thread_network help` shows the commands, and `cmd thread_network ot-ctl state` talks to the daemon.

A product that does not have a radio must not declare its feature, for example `android.hardware.uwb`, and must remove the HAL. The framework then does not start the service, and saves its memory.

### Which application receives a tag {#sec-net-nfc-dispatch}

A tag is presented, and one application must react. The order is in `NfcDispatcher.dispatchTag()`:

![How a tag finds its application (Android 17)](figures/ch36-nfc.pdf){#fig-net-nfc width=92%}

- Nothing happens if the screen is off or locked. The antenna is normally not even polled.
- The application in front is first. With `enableForegroundDispatch()` it receives an intent before all the others. With `enableReaderMode()` the dispatcher is not used at all: the tag goes directly to a callback. This is the right choice for
  a terminal that has one application.
- Two uses belong to the system: a tag that describes a Bluetooth accessory, and one that contains a Wi-Fi configuration.
- Then the content decides. [NDEF]{.idx key="NDEF"} is the standard format of the messages in a tag: a list of records with a type. A record of the type *Android Application Record* names a package; it is started, or the store is opened at its page. Otherwise
  the first record gives a MIME type or a URI, and the usual resolution applies, with the action `NDEF_DISCOVERED`.
- Without an answer, the technology of the tag is used (`TECH_DISCOVERED`, with a list in an XML file), then `TAG_DISCOVERED`.

The rules for Web addresses are new. Since Android 16, a tag with an `https` address sends `VIEW`, not `NDEF_DISCOVERED`; in Android 17, the user must confirm, except for a verified link of an application [@net-nfc-doc]. A product that started its application with an address
in a tag must change: use an application record, or your own MIME type.

## Reading a network problem {#sec-net-debug}

Go from the outside to the inside, and stop at the first wrong answer.

| Question | Command | What to look for |
|---|---|---|
| Is there a network? | `dumpsys connectivity --short` | the default network, the agents |
| Does it work? | `dumpsys connectivity --diag` | pings, DNS, and TLS probes of each network |
| Is it validated? | `dumpsys connectivity` | `IS_VALIDATED`, the log of the probes |
| Are the names resolved? | `dumpsys dnsresolver` | errors and timeouts per server |
| Is this application blocked? | `dumpsys connectivity trafficcontroller` | the chains and the UID |
| Is the route right? | `ip route get ADDRESS mark 0x10064` | table and interface |
| What is on the wire? | `tcpdump -i any -w file` | first with, then without the application |
| Which addresses did DHCP give? | `dumpsys network_stack` | log of `IpClient` per interface |

: From the symptom to the layer {#tbl-net-debug}

The second line deserves to be known. The service tests each network from the device, with its own marks, and prints the result:

```
$ dumpsys connectivity --diag
NetworkDiagnostics:ifaces{buried_eth0} index{15} network{100} nethandle{432902426637}
  .  ICMPv4 payloadLength{0} dst{8.8.8.8} src{192.168.97.2:38881}: SUCCEEDED: 1/1 (10ms)
  .  ICMPv4 payloadLength{1472} dst{8.8.8.8} src{192.168.97.2:38880}: SUCCEEDED: 1/1 (10ms)
  .  ICMPv4 payloadLength{0} dst{192.168.97.1} ...: SUCCEEDED: 1/1 (3ms)
  .  DNS UDP dst{8.8.8.8} ... qname{165694-android-ds.metric.gstatic.com}: ... NOERROR (16ms)
  .  DNS TLS dst{8.8.8.8} ...: SUCCEEDED: 1/1 NOERROR (54ms)
```

The two sizes of the ping find an MTU problem, the gateway separates the local link from the provider, and the last lines separate UDP from TLS. One trap remains: a command typed in the root shell runs with UID 0, which no chain blocks. To see what an application sees, use its UID: `su 10069 ping -c 1 8.8.8.8`.

::: exercises
1. Run `ethconf watch 5` without the cable. What do you receive, and what does `dumpsys connectivity` show for the request during these five seconds?
2. Open the browser on the device, and compare `netmaps uids` before and after a page. Which UIDs changed, besides the one of the browser? Explain UID 1051.
3. Turn on Data Saver with `cmd netpolicy set restrict-background true`. Which map changed? Turn it off.
4. Send a `ping` with the UID of an application in the background, then make the application visible and try again. Which rule appeared in `netmaps rules`?
5. Two ports: `eth0` goes to the company network, `eth1` to a machine at 10.0.0.1 without Internet. Write the overlay, and the `NetworkRequest` of the application that talks to the machine.
6. A vendor daemon in C opens a TCP connection to a server. It must use the modem even when Wi-Fi is connected. Which function of the NDK (`android/multinetwork.h`) does it need, and which condition must the network fulfill?
7. A customer has a firewall that blocks everything except its own servers. The tablets show "no Internet access", and applications refuse to work. Give two solutions, one on the server side.
8. A badge reader must open your application when a tag is presented, and nothing else. The tags already contain the address `https://example.org/badge/17`. What happens in Android 17, and what do you change: the tags, the application, or both?
:::
