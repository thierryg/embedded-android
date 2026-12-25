# Telephony {#ch-telephony}

The modem is a second computer with its own operating system, and the telephony of Android is the conversation with it. This chapter follows this conversation: the processes, the radio HAL, a message, a call, and the set-up of a data connection. The virtual device has an emulated modem, so all of it can be observed without an operator. The last section is about products: a tablet without telephony, a router with a data-only modem, a modem on USB.

## Who does what {#sec-tel-processes}

Four processes share the work.

![Processes of telephony](figures/ch37-processes.pdf){#fig-tel-processes width=100%}

**The phone process.** [`com.android.phone`]{.idx key="com.android.phone"} is a persistent application with the UID `radio`. Its package is `TeleService` (`packages/services/Telephony`), but the largest part of its code is the library `telephony-common` (`frameworks/opt/telephony`). An object `Phone` exists for each SIM slot, with its trackers: state of the SIM (`UiccController`), registration on the network (`ServiceStateTracker`), calls (`GsmCdmaCallTracker`), messages (`InboundSmsHandler`), data (`DataNetworkController`). The class [`RIL`]{.idx key="RIL!RIL.java"} (`RIL.java`, 6000 lines) turns the operations into requests to the vendor.

**system_server** contains two services. [`Telecom`]{.idx key="Telecom"} manages the calls in general: which call has the audio, the call screen, the Bluetooth headset, the applications of Internet telephony. A cellular call is only one kind of call for it, given by a `ConnectionService` of the phone process. [`TelephonyRegistry`]{.idx key="TelephonyRegistry"} is a notice board: the phone process writes the states there, and the applications that registered a `TelephonyCallback` receive them, after a check of their permissions.

**The radio HAL**, a process of the vendor, translates for the modem.

**The IMS service**, optional, belongs to the operator or the vendor: see below.

In Android 17 a part of this is a module that Google updates, the APEX `com.android.telephonycore` (`packages/modules/Telephony`). On our device it already contains the public classes of telephony and the service Telecom.

```
$ dumpsys telephony.registry
last known state:
  Phone Id=0
    mCallState=0
    mServiceState={mVoiceRegState=0(IN_SERVICE), mDataRegState=0(IN_SERVICE), ...
      mOperatorAlphaLong=Android Virtual Operator ...
    mDataConnectionState=2
    mTelephonyDisplayInfo=TelephonyDisplayInfo {network=NR, overrideNetwork=NONE, ...
```

This dump is the first one to read. It answers "what does Android believe about the network?", and it hides the identifiers (cell, numbers) that the reader has no right to see.

## The radio HAL {#sec-tel-hal}

The [radio HAL]{.idx key="HAL!radio"} is the largest interface of Android: `hardware/interfaces/radio/aidl` has eight parts, with more than two hundred requests.

| Package | Requests | Subject |
|---|---|---|
| `radio.config` | 12 | number of slots and modems, features supported by the HAL |
| `radio.modem` | 18 | power, identity, capabilities, reset |
| `radio.sim` | 37 | PIN, files of the card, logical channels, applications |
| `radio.network` | 55 | registration, signal, scan of the networks, preferences |
| `radio.data` | 19 | set-up and release of data connections, slices |
| `radio.voice` | 39 | calls, supplementary services, emergency |
| `radio.messaging` | 23 | SMS, cell broadcast |
| `radio.ims` | 9 | hints for IMS traffic |

: The AIDL interfaces of the radio {#tbl-tel-hal}

All follow the same model. The interface is `oneway`: a request returns at once, with nothing. Its answer comes later through a second interface, and the news that nobody asked for through a third. For the data, these are `IRadioData`, `IRadioDataResponse`, and `IRadioDataIndication`, and the framework gives its two callbacks with `setResponseFunctions()`. A serial number joins an answer to its request. The reason is time: a scan of the networks takes a minute, and the modem can speak at any moment.

There is one instance per slot (`slot1`, `slot2`). `RIL.java` looks at the features of the device before it looks for a service: without `android.hardware.telephony.calling` it does not expect `radio.voice`, without `...telephony.messaging` no `radio.messaging`. So a HAL can be partial, and the features must say so.

The log has a buffer of its own, and each exchange is a line. `>` is a request, `<` an answer, `[UNSL]` an indication:

```
$ logcat -b radio -d | grep RILJ
17:22:34.312 RILJ : [UNSL]< UNSOL_RESPONSE_NEW_SMS [PHONE0]
17:22:34.337 RILJ : [0224]> SMS_ACKNOWLEDGE success = true cause = 0 [PHONE0]
17:22:34.338 RILJ : [0224]< SMS_ACKNOWLEDGE  [PHONE0]
17:22:38.011 RILJ : [UNSL]< UNSOL_CALL_RING  [PHONE0]
17:22:38.012 RILJ : [UNSL]< UNSOL_RESPONSE_CALL_STATE_CHANGED [PHONE0]
17:22:38.013 RILJ : [0225]> GET_CURRENT_CALLS [PHONE0]
17:22:38.014 RILJ : [0225]< GET_CURRENT_CALLS {[id=1,INCOMING,toa=145,norm,mt,...] } [PHONE0]
```

::: {.history title="From the 2014 course"}
The slides show the daemon [`rild`]{.idx key="RIL!rild"}: `system_server` and the phone application wrote to the socket `/dev/socket/rild`, and `rild` loaded a library of the vendor, `libril-vendor.so`, through the C interface of `ril.h`. HIDL interfaces replaced the socket in Android 8, and AIDL interfaces replaced HIDL. The sources of `rild`, `libril`, and `reference-ril` are still in `hardware/ril`, for old vendor code, but the build does not include them unless the product asks (`use_aosp_rild`). In the same years the phone switched from "circuit" calls to IP, and `ril.h` still speaks of the first.
:::

### Below the HAL {#sec-tel-at}

How the HAL speaks to the modem is the vendor's business. In phones, the modem is in the SoC and the messages go through shared memory, with a private or a published protocol (QMI for Qualcomm). Modules on USB offer MBIM or QMI, and always the oldest protocol, the [AT commands]{.idx key="AT commands"}: lines of text, invented for modems on a telephone line.

The HAL of the emulators uses this last one (`device/generic/goldfish/hals/radio`). It is the best code to read before writing a radio HAL: 9000 lines, one class per interface, and a queue that sends one command at a time (`AtChannel`). On the other side, on the host, `modem_simulator` answers. Its port is in a property, and it accepts several connections, so a program can join the conversation. This is the example `37-modem-at`; with the option `-d` it also speaks to a real modem on a serial port:

```{.c include="37-modem-at/atcmd.c" snippet="open"}
```

```
# atcmd AT+CSQ 'AT+COPS?' 'AT+CEREG?' 'AT+CGDCONT?' AT+FOO
> AT+COPS?
+COPS: 0,2,311740
OK
> AT+CEREG?
+CEREG: 2,1,"2142","0000B804",11
OK
> AT+CGDCONT?
+CGDCONT: 1,"IP","akcell.mobi",192.168.97.2/30,0,0
OK
> AT+FOO
+CME ERROR: 4
```

The operator is `311740`: 311 is the country (MCC), 740 the network (MNC). The device is registered (`1`) on technology 11, 5G. Context 1 is the data connection, with its access point name and its address. All the state that Android displays comes from answers of this kind. When a modem misbehaves on a new board, a terminal like this one is the way to know on which side the fault is. Two warnings for a real modem: stop the HAL first, or its answers and yours mix; and most modules have several AT ports, one of them free for tests.

## A message and a call {#sec-tel-sms}

The simulator also accepts commands that a real modem does not have, and that play the network. `AT+REMOTESMS` delivers a message. Its argument is a [PDU]{.idx key="SMS!PDU"}, the binary form of a short message in the standard, which the script `network.sh` builds: number of the sender with the digits swapped two by two, alphabet, length, text.

```{.bash include="37-modem-at/network.sh" snippet="pdu"}
```

```
# network.sh sms +16505550142 'Bonjour: 21 C'
$ content query --uri content://sms/inbox --projection address:body
Row: 0 address=+16505550142, body=Bonjour: 21 C
```

The path of a message shows how Android protects something that must not be lost. The HAL gives the PDU in an indication. `GsmInboundSmsHandler` takes a wake lock, decodes the message, and writes it in the table `raw` of the provider. Only then does it acknowledge (`SMS_ACKNOWLEDGE`, 25 ms after the arrival in the log above); without this, the network would send again. When all the parts of a long message are present, it sends the broadcast `SMS_DELIVER` to a single application, the *default SMS application*, which stores it. The others receive `SMS_RECEIVED` if they have the permission. After a crash at any point, the parts that are in `raw` are processed again.

`AT+REMOTECALL` rings the device. The modem says `RING`; `RIL.java` asks for the list of calls, `Telecom` creates a call, stops the music, starts the ringtone, and shows the call screen. `mCallState` goes to 1 (ringing), to 2 when somebody answers, then to 0:

```
# network.sh call +16505550142
$ dumpsys telephony.registry | grep -m2 mCall
    mCallState=1
    mCallIncomingNumber=+16505550142
$ input keyevent KEYCODE_CALL
# atcmd AT+CLCC
+CLCC: 1,1,0,0,0,"16505550142",145
# network.sh hangup +16505550142
```

These two commands make the tests of a telephony application automatic. The host package of Cuttlefish has a tool for the same purpose, `cvd_send_sms`; it did not find the simulator in our installation, and the script replaces it.

## A data connection {#sec-tel-data}

The last chapter ended at the *telephony provider*, which offers networks of the type cellular. Here is what is behind the offer. The class [`DataNetworkController`]{.idx key="DataNetworkController"} receives the requests that `ConnectivityService` cannot satisfy otherwise. For each one it answers three questions.

**Is data allowed?** The user setting, roaming, the state of the SIM, a call in progress on an old network, the registration: `DataEvaluation` collects the reasons to refuse.

**With which profile?** An [APN]{.idx key="APN"}, *access point name*, names the gateway of the operator, and the type of traffic that may use it: `default` for the Internet, `mms`, `ims`, `ia` for the first attachment. The list for all the operators of the world is the file `/product/etc/apns-conf.xml`, which the telephony provider loads in a database at the first boot and after an update (3694 entries on our image). `DataProfileManager` keeps the lines whose MCC and MNC are those of the SIM.

**By which way?** The modem, or Wi-Fi with a tunnel to the operator (IWLAN). An optional service chooses (`QualifiedNetworksService`).

Then a `DataNetwork` is created. It is a state machine: Connecting, Connected, Handover, Disconnecting, Disconnected. Switching the mobile data off and on shows its life in the radio log:

```
$ cmd phone data disable ; sleep 2 ; cmd phone data enable
$ logcat -b radio -d
17:22:59.171 DNC-0    : Re-evaluating 1 existing data networks due to DATA_ENABLED_CHANGED
17:22:59.179 RILJ     : [0230]> DEACTIVATE_DATA_CALL cid = 1 reason = NORMAL
17:23:01.368 DNC-0    : Data evaluation: ... Data allowed reason: NORMAL, candidate profile=...
17:23:01.382 RILJ     : [0232]> SETUP_DATA_CALL,reason=NORMAL,accessNetworkType=NGRAN,
                        dataProfile=[... TelAlaska Cellular, 1430, 311740, akcell.mobi, ...
17:23:01.387 RILJ     : [0232]< SETUP_DATA_CALL DataCallResponse: { cause=NONE(0x0) cid=1
                        ifname=buried_eth0 addresses=[192.168.97.2/30] dnses=[/8.8.8.8] ...
17:23:01.388 DN-107-C : ConnectedState: network connected.
17:23:01.521 DNC-0    : onDataNetworkValidationStatusChanged: ... validation status=VALID
```

```{.seq caption="Set-up of a data connection" #fig-tel-data}
participants: Connectivity, DataNetworkController, RIL, Radio HAL, Modem
Connectivity -> DataNetworkController: onNetworkNeeded(cellular, INTERNET)
DataNetworkController: allowed? APN? transport?
DataNetworkController -> RIL: setupDataCall(profile)
RIL -> Radio HAL: IRadioData.setupDataCall(serial 232)
Radio HAL -> Modem: AT+CGDCONT, AT+CGACT or QMI
Modem --> Radio HAL: address, DNS, gateway, MTU
Radio HAL: brings the interface up, sets the address
Radio HAL --> RIL: setupDataCallResponse(232)
DataNetworkController -> Connectivity: network agent 107
```

The answer names a network *interface*. The HAL has created it, or has received it from the kernel driver of the modem, and the packets then go from the kernel to the modem without passing through the HAL. The rest is the business of `ConnectivityService`: number, routes, validation. If the set-up fails, the cause decides what follows: `DataRetryManager` tries again after a delay which grows, or never if the operator says that the subscription does not allow it. If the connection is up but no packet comes back, `DataStallRecoveryManager` goes through steps: ask for the list of data calls, restart the connection, restart the radio, reset the modem.

### From power-on to the Internet {#sec-tel-start}

The airplane mode is the simplest way to see the whole start of a radio, because it cuts the power of the modem (`cmd connectivity airplane-mode enable`, then `disable`). The log gives the order, and the figure the times on the virtual device.

```{.gantt caption="Start of the radio (milliseconds)" end="2100" step="300" #fig-tel-start}
radio on: 0-17
read the SIM: 17-99
search a network: 99-1036
state, then evaluation: 1036-1444
data connection: 1444-1640
validation: 1640-2045
```

1. `RADIO_POWER on = true`, then the indication `radioStateChanged: ON`.
2. `simStatusChanged`: the framework reads the card, its applications, and its files. A SIM with a PIN stops here until the user types it.
3. `networkStateChanged`: the framework asks for the operator, then the registration for data and for voice. The first answer is `NOT_REG_MT_NOT_SEARCHING_OP`, the second `REG_HOME`, one second later. On a real network this step takes from two seconds to a minute.
4. The change of the service state starts the evaluation of the requests that wait. The first ones were refused with the reason `NOT_IN_SERVICE`. Now an APN is found.
5. `SETUP_DATA_CALL`, the network agent, and the validation of [chapter 44](#ch-connectivity).

On a board where the data does not come, find in the log the last step that succeeded. A device blocked at step 2 has a problem with the card or its files; at step 3, with the antenna, the bands, or the subscription; at step 4, with the APN or the settings; at step 5, with the interface or the routes.

## The configuration of an operator {#sec-tel-carrier}

Every operator has its own rules: a name to display, the services that are open, timers, the way to reach the voice mail. They are in the [carrier configuration]{.idx key="carrier configuration"}, about 850 keys of `CarrierConfigManager`. The value of a key is the last one found in this order: the default of the code, the XML files of the package `com.android.carrierconfig`, and an application of the operator itself. This application, installed from a store, has special rights because the SIM contains the hash of its certificate (*carrier privileges*) [@tel-carrier-doc].

Each value can be read, and changed for a test, on a development device:

```
# cmd phone cc get-value -s 0 carrier_volte_available_bool
carrier_volte_available_bool            BOOLEAN         false
# cmd phone cc set-value -s 0 carrier_volte_available_bool true
# cmd phone cc clear-values -s 0
```

A product sold with one operator puts its values in the XML files, not in the code. If your device shows an unknown operator, the `carrier id` is missing: a number that Android finds in a database from the content of the SIM, and that is the key of the XML files.

### IMS {#sec-tel-ims}

4G and 5G networks carry only packets. Voice is an application on top of them, [IMS]{.idx key="IMS"}: SIP to establish the call, RTP for the sound, on a data connection of type `ims` with a guaranteed quality. Without IMS a phone on these networks cannot call at all, once the operator has closed its 2G and 3G.

AOSP contains the framework (`ImsResolver`, `ImsPhone`, the classes `MmTelFeature` and `RcsFeature`), but no implementation. It binds to a package that contains an `ImsService`, named by the configuration of the device or of the operator; on our device `cmd phone ims get-ims-service` prints nothing. The implementation comes with the modem, and its certification by each operator is the long part of a phone project. The module `ImsMedia` gives a common part, the audio path (RTP, codecs, jitter buffer), with the HAL `radio.ims.media` to do it in the modem.

### Satellite {#sec-tel-satellite}

Recent modems reach satellites, and this is a large part of the new code of telephony (`SatelliteController`). Two cases exist. In the first, the satellite is one more cell of the operator (*NTN*, non-terrestrial network), and the framework restricts the data to the applications that declared that they accept a very slow link; the network then does not have the capability `NOT_BANDWIDTH_CONSTRAINED`. In the second, a private protocol carries emergency messages, and the vendor provides a service (`SatelliteService`). Cuttlefish contains a simulated one.

### eSIM {#sec-tel-esim}

An [eSIM]{.idx key="eSIM"} is a secure chip soldered on the board, the eUICC, in which subscriptions are installed as *profiles*. The download needs a program, the [LPA]{.idx key="LPA"} (*local profile assistant*), which authenticates the server of the operator and gives the encrypted profile to the chip [@tel-esim-doc]. Android defines its place: a system application with a service that extends `EuiccService`. The framework finds it (`EuiccConnector`), and applications of operators use `EuiccManager`. The commands to the chip pass through `EuiccCardManager`, then through logical channels of `IRadioSim`. AOSP contains no LPA. The vendor of the chip usually sells one, and the feature `android.hardware.telephony.euicc` announces it. A device without a screen needs a variant of the standard for machines, where the server decides; the user interface of the LPA is then replaced by a management service.

## Telephony on a product {#sec-tel-product}

Most embedded devices are in one of these situations:

| Product | HAL | Configuration |
|---|---|---|
| No modem | none | do not inherit `telephony_*.mk`; no feature `android.hardware.telephony`; `config_voice_capable`, `config_sms_capable`, `config_mobile_data_capable` at false |
| Data only | config, modem, sim, network, data | features `telephony.data` and `telephony.subscription`, not `calling` nor `messaging`; voice and SMS at false |
| Modem seen as a network card | none | network of type Ethernet, `usb0` |
| Phone | all | IMS, eSIM, operators, emergency calls |

: Four products {#tbl-tel-products}

**No modem.** The package `TeleService` is in `handheld_system.mk`, and stays in most images. Without the feature it creates no `Phone` and does nothing. Forgetting the overlay `config_voice_capable` leaves entries for calls in the settings. The opposite mistake, a feature declared without its HAL, is worse: every request then fails with `RADIO_NOT_AVAILABLE`, and applications believe that a network will come.

**Data only.** This is the case of a router, a car, or a meter: see the next section.

**A modem as a network card.** Many USB modules have a mode where they establish the connection alone and show an Ethernet interface (ECM, NCM, or RNDIS). `EthernetService` follows `usb0` ([chapter 44](#ch-connectivity)), and the product has Internet access without any radio HAL. The price: no signal in the status bar, no settings for the SIM, and a network that Android believes to be free of charge. For the last point, give the interface the transport of a cellular network and remove the capability `NOT_METERED` in the overlay `config_ethernet_interfaces`. A daemon of the vendor sends the AT commands for the PIN and the APN.

On other Linux systems, [ModemManager]{.idx key="ModemManager"} has the role of the radio HAL and of a part of the framework: a daemon with plugins for hundreds of modules, which speaks AT, QMI, and MBIM, and offers one D-Bus interface to NetworkManager. The idea returns often to port it under a radio HAL. It is possible, since both sides are local processes, but the two models differ on who decides: ModemManager wants to keep the state of the connection itself, and `DataNetworkController` also. A HAL written on `libqmi` or `libmbim` for one module is usually shorter.

### A small radio HAL {#sec-tel-minradio}

A HAL without voice and messages is a reasonable project, because AOSP contains the beginning. The directory `hardware/interfaces/radio/aidl/minradio` has a library, [`libminradio`]{.idx key="HAL!radio, minimal"}, with a base class for each of the five interfaces that remain. The base classes keep the callbacks, print each call in the radio log, and answer "not supported" to what your code does not override. An example service, for the network of Cuttlefish, shows what to write. This is its data connection, a little shortened (`minradio-example/impl/RadioData.cpp`):

```cpp
ScopedAStatus RadioData::setupDataCall(int32_t serial, aidlCommon::AccessNetwork accessNetwork,
                                       const aidl::DataProfileInfo& dataProfileInfo, ...) {
    bool ifaceOk = netdevice::setAddr4("buried_eth0", "192.168.97.2", 30);
    ifaceOk = ifaceOk && netdevice::up("buried_eth0");
    if (!ifaceOk) {
        respond()->setupDataCallResponse(errorResponse(serial, RadioError::INTERNAL_ERR), {});
        return ok();
    }
    aidl::SetupDataCallResult result{
            .cause = aidl::DataCallFailCause::NONE,
            .cid = setupDataCallCid(),
            .active = aidl::SetupDataCallResult::DATA_CONNECTION_STATUS_ACTIVE,
            .type = aidl::PdpProtocolType::IP,
            .ifname = "buried_eth0",
            .addresses = {{ .address = "192.168.97.2/30", ... }},
            .dnses = {"8.8.8.8"},
            .gateways = {"192.168.97.1"},
            ...
    };
    setupDataCallBase(result);
    respond()->setupDataCallResponse(noError(serial), result);
    return ok();
}
```

The structure is the one of every method. The Binder call returns `ok()` in all cases: this only says that the request was received. The success or the failure is in the response, with the serial number. A HAL for a real modem sends its commands from a thread of its own, returns at once, and calls `respond()` when the modem has answered.

The other parts of the minimum are these:

- The first indication, `rilConnected()`, tells the framework that the HAL speaks to its modem. Before it, the framework asks nothing. Send it again when the modem has restarted, and the framework reads all the states again.
- `IRadioSim` must give the state of the card and read files on it (`iccIoForApp`): the operator number, and the identity of the subscription, come from these files. `libminradio` has a small file system in memory for a modem that hides the SIM.
- `IRadioNetwork` reports the registration and the signal. The framework polls the registration after each `networkStateChanged()`. A HAL that forgets this indication shows an old state for ever.
- The tests: `VtsHalRadioTargetTest` in `hardware/interfaces/radio/aidl/vts` calls every method and checks that a response comes.

## Emergency, privacy, and debugging {#sec-tel-debug}

A phone has legal obligations. An emergency call must work without a SIM, with a locked screen, from any network; the numbers come from the modem, the SIM, and a database (`packages/services/Telephony/ecc`). Test it with the operator's test equipment, never on a real network. `cmd phone emergency-number-test-mode` adds a harmless number to the list.

The modem knows things that identify a person: the numbers of the device (IMEI) and of the subscription (IMSI), the phone number, the cell, which gives the position. Each has its rule, in one class, [`TelephonyPermissions`]{.idx key="TelephonyPermissions"}. An ordinary application no longer obtains the IMEI, even with `READ_PHONE_STATE`: it needs the privileged permission `READ_PRIVILEGED_PHONE_STATE`, or the carrier privileges. The cell requires the location permission. A fleet application that used the IMEI as an identifier must be the owner of the device in the sense of `DevicePolicyManager`, or use another number.

To debug, three places: the buffer `radio` of the log, `dumpsys telephony.registry` for the result, and `dumpsys activity service TelephonyDebugService` for the internal state of each tracker (2200 lines on our device, with the history of the state machines). `cmd phone` has the switches. Bug reports of telephony are useless without the radio buffer, which turns over quickly: enlarge it with `logcat -b radio -G 16M` before the test.

::: exercises
1. Send a message of 100 characters with `network.sh sms`. What happens, and which field of the PDU is the limit? What does a real network do with a long message?
2. Run `atcmd -w 30` in one shell, and send a message from another. Which lines come, and which connection receives them?
3. Follow the command `AT+REMOTESIGNAL:20` from the simulator to the icon of the status bar. Which log lines and which dump show it?
4. Turn mobile data off, then run `ethconf watch 5` of chapter 36 and `dumpsys connectivity`. Which provider keeps its offer? Turn data on again.
5. Display the preferred APN with `content query --uri content://telephony/carriers/preferapn`. Add a wrong APN in the settings, select it, and find the cause of the failure in the log. Restore the first one.
6. Your product has a USB modem and needs signal strength, SIM PIN, and data. Compare the two designs, a radio HAL on `libminradio` and an Ethernet interface with a daemon, on three criteria.
7. Why are the answers of the radio HAL a separate interface, and not the return value of the methods? Give two reasons, one of which concerns the threads of Binder.
:::
