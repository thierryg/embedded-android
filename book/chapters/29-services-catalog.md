# The Catalog of the Services {#ch-catalog}

The virtual device of this book answers `service list` with 367 names. What are they, who provides them, and which ones matter for a product? The
first half of this chapter is a reference: all the names, by subject, with the class or the process behind each one. The second half
describes the services that have no chapter of their own, and which an embedded product meets anyway:
notifications, settings, users, device policy, roles, and others.

## Reading the list {#sec-catalog-list}

A name in `servicemanager` says nothing about the process behind it. The driver knows: `dumpsys --pid NAME` asks it. `examples/29-service-map`
applies this to all the names, and adds the SELinux type:

```{.bash include="29-service-map/collect.sh" snippet="collect"}
```

```console
$ ./svcmap.py summary device.map
  236 system_server
   10 /apex/com.google.cf.rild/bin/hw/android.hardware.radio-service.cuttlefish
    9 com.android.phone
    7 /system/bin/keystore2
...
  367 services, 81 processes
```

Two thirds of the names are in one process. The others are the HALs (53 processes, in `/vendor` or in
APEXes), the native daemons, and some persistent applications. A second command, `svcmap.py
diff`, compares two devices. Run it between your product and Cuttlefish, or between
two builds: it shows in a second what a merge or an overlay has removed.

Three remarks before the tables:

- **A name is not a feature.** `fingerprint` exists on a device without a sensor. Applications ask
  `PackageManager.hasSystemFeature()` ([chapter 38](#ch-customizing)).
- **A name without an interface** (22 here, among them `meminfo` and `battery`) exists only to be called by `dumpsys` or `cmd`.
- **The name for `getSystemService()` can differ** from the one in the list: `Context.LOCATION_SERVICE` is `location`, but
  `Context.WIFI_P2P_SERVICE` is `wifip2p` and `Context.STORAGE_SERVICE` (`"storage"`) finds `mount`.

::: {.history title="From the 2014 course"}
The slides presented ten services of `frameworks/base/services/java`, 3.5 MB of sources in about 100 files, and advised to read the code. It is still good advice, but
`MountService` is now `StorageManagerService` (the name `mount` remains), the code is in more than forty
directories `services/*`, and a part of it has left the tree: Wi-Fi, connectivity, tethering, permissions, statistics, app search, and
others are in Mainline modules, which Google updates on commercial devices.
:::

## All the names {#sec-catalog-tables}

In the tables, "dump" means a name that exists for `dumpsys` only. The class belongs to
`system_server`, unless a process is given. The sign `~` replaces
`ManagerService`, or `Service` alone: `Activity~` is `ActivityManagerService`. Three points announce other classes.

### Activities, processes, packages {#sec-catalog-am}

[Chapters 24](#ch-am), [32](#ch-memory), and [33](#ch-packages) describe the main ones.

| Service | Class | Role |
|:---------------------------------|:---------------------------------------------|:------------------------------------------|
| `activity` | `Activity~` | processes, services, broadcasts, providers |
| `activity_structured` | same | a part of the same interface, for native code |
| `activity_task` | `ActivityTask~` | activities, tasks, recent applications |
| `uri_grants` | `UriGrants~` | temporary access to a `content://` address |
| `processinfo`, `procstats` | `ProcessStats~`... | state of a process; memory use over hours |
| `meminfo`, `cpuinfo`, `gfxinfo`, `dbinfo`, `cacheinfo` | dump | memory, CPU, frames, databases, caches of the processes |
| `memory_budget` | `MemoryBudget~` | memory that an application promises not to exceed |
| `app_binding` | `AppBindingService` | keeps some applications bound, such as the default SMS one |
| `usagestats` | `UsageStatsService` | use of each application, standby buckets |
| `pinner` | `PinnerService` | locks the files of critical applications in memory |
| `scheduling_policy` | `SchedulingPolicy~` | real-time priority for the threads of audio |
| `resources` | `Resources~` | dump of the loaded resources of a process |
| `package`, `package_native` | `Package~` | installed packages; the second one for native code |
| `installd` | `installd` (daemon) | directories and files of the applications |
| `artd` | `artd` (daemon) | ahead-of-time compilation |
| `permissionmgr`, `legacy_permission`, `permission_checker` | `Permission~`... | grants, and combined check of permission and app op |
| `permission` | `Activity~` | check of a permission by native code |
| `appops` | `AppOpsService` | control and history of the sensitive operations |
| `role` | `RoleService` | default applications |
| `ecm_enhanced_confirmation` | `EnhancedConfirmation`... | restricts dangerous settings for sideloaded applications |
| `launcherapps`, `shortcut` | `LauncherApps~`, `ShortcutService` | what a launcher displays |
| `crossprofileapps` | `CrossProfileApps~` | from the personal to the work profile |
| `domain_verification` | `DomainVerification~` | web links that open an application |
| `app_hibernation` | `AppHibernation~` | applications not used for months |
| `app_integrity`, `background_install_control` | `AppIntegrity~`... | rules at installation; what was installed silently |
| `file_integrity` | `FileIntegrity~` | fs-verity for the files of applications |
| `rollback` | `Rollback~` | return to the previous version of a package |
| `incremental`, `dataloader_manager` | `DataLoader~`... | start of an application before its complete download |
| `overlay` | `Overlay~` | resource overlays, [chapter 38](#ch-customizing) |
| `platform_compat`, `platform_compat_native` | `PlatformCompat` | behavior changes per `targetSdkVersion` |
| `webviewupdate` | `WebViewUpdate~` | choice of the WebView package |
| `system_config` | `SystemConfig~` | contents of `/system/etc/permissions` and `sysconfig` |

: Activities, processes, packages {#tbl-catalog-am}

### Windows, display, interface {#sec-catalog-ui}

[Chapters 27](#ch-windows) and [40](#ch-graphics).

| Service | Class or process | Role |
|:---------------------------------|:---------------------------------------------|:------------------------------------------|
| `window`, `window_native` | `Window~` | windows, focus, animations |
| `display` | `Display~` | displays, modes, brightness |
| `color_display` | `ColorDisplay~` | night light, color correction |
| `SurfaceFlinger`, `SurfaceFlingerAIDL` | `surfaceflinger` | composition |
| `gpu`, `graphicsstats` | `gpuservice`, `GraphicsStats~` | GPU drivers; statistics of frames |
| `device_state`, `android.frameworks.` `devicestate.IDeviceStateService/default` | `DeviceState~` | posture of a foldable device; the second name for vendor code |
| `input`, `inputflinger` | `Input~` | input devices and their events |
| `input_method`, `textservices` | `InputMethod~`... | keyboards, spelling |
| `statusbar` | `StatusBar~` | link between the framework and SystemUI |
| `notification` | `Notification~` | [see below](#sec-catalog-notification) |
| `wallpaper`, `theme` | `Wallpaper~`... | wallpaper, and the colors chosen from it |
| `dreams` | `Dream~` | screen savers |
| `uimode`, `DockObserver` | `UiMode~` | night, car, and television modes; docking station |
| `appwidget`, `slice` | `AppWidgetService`... | pieces of applications in the launcher |
| `clipboard` | `ClipboardService` | [see below](#sec-catalog-content) |
| `accessibility` | `Accessibility~` | [see below](#sec-catalog-assist) |
| `autofill`, `credential` | `Autofill~`... | [see below](#sec-catalog-assist) |
| `locale`, `grammatical_inflection` | `Locale~`... | language and grammatical gender per application |
| `font` | `Font~` | fonts updated without the system |
| `texttospeech`, `textclassification` | `TextToSpeech~`... | speech; recognition of addresses, numbers |
| `search` | `Search~` | activities that answer a search |
| `print` | `Print~` | print services and queue |
| `game` | `Game~` | performance modes per game |
| `sensitive_content_protection_service` | `SensitiveContent`... | hides codes during a screen share |
| `virtualdevice`, `virtualdevice_native` | `VirtualDevice~` | applications displayed on another machine |
| `task_continuity` | `TaskContinuity~` | a task continues on another device |

: Windows, display, interface {#tbl-catalog-ui}

### Power, jobs, time {#sec-catalog-power}

[Chapter 35](#ch-power).

| Service | Class or process | Role |
|:---------------------------------|:---------------------------------------------|:------------------------------------------|
| `power`, `performance_hint` | `Power~`... | wake locks, sleep; sessions of the power HAL |
| `suspend_control`, `suspend_control_internal`, `android.system.suspend.` `ISystemSuspend/default` | suspend service | automatic suspend; the last name for HALs |
| `battery`, `batteryproperties`, `batterystats`, `powerstats` | `BatteryService`... | state of the battery, consumption |
| `thermalservice`, `hardware_properties` | `Thermal~`... | temperatures and limits |
| `deviceidle` | `DeviceIdleController` | Doze |
| `jobscheduler`, `alarm` | `JobScheduler~`, `Alarm~` | deferred work, alarms |
| `time_detector`, `network_time_update_service` | `TimeDetector~`... | clock of the device, NTP |
| `time_zone_detector`, `location_time_zone_manager`, `country_detector` | `TimeZoneDetector~`... | time zone, country |

: Power, jobs, time {#tbl-catalog-power}

### Users, policy, security {#sec-catalog-security}

[Chapters 40](#ch-security) and [51](#ch-keys); the last lines, [chapter 52](#ch-avf).

| Service | Class or process | Role |
|:---------------------------------|:---------------------------------------------|:------------------------------------------|
| `user` | `User~` | [see below](#sec-catalog-users) |
| `multiuser_compliance_logger` | dump | features that ignore the existence of several users |
| `account` | `Account~` | accounts and tokens |
| `device_policy` | `DevicePolicy~` | [see below](#sec-catalog-policy) |
| `supervision`, `restrictions` | `SupervisionService`... | parental control; restrictions of applications |
| `content_restriction`, `content_safety` | `ContentRestriction~`... | classification of contents by a chosen application |
| `lock_settings` | `LockSettings~` | PIN, password, keys derived from them |
| `trust`, `trust_token` | `Trust~`... | reasons to stay unlocked; proofs between devices |
| `biometric`, `auth`, `fingerprint`, `face`, `authentication_policy` | `BiometricService`... | biometric authentication |
| `oem_lock`, `persistent_data_block` | `OemLockService`... | unlocking of the bootloader; protection after a factory reset |
| `android.system.keystore2.` `IKeystoreService/default` | `keystore2` | keys of the applications |
| `android.security.` + `apc`, `authorization`, `compat`, `legacykeystore`, `maintenance`, `metrics` | `keystore2` | other interfaces of Keystore |
| `android.security.identity` | `credstore` | mobile driving license |
| `android.service.gatekeeper.` `IGateKeeperService` | `gatekeeperd` | verification of the PIN |
| `keychain_manager`, `sec_key_att_app_id_provider`, `remote_provisioning` | | certificates; identity in the attestation of keys; new attestation keys |
| `attestation_verification` | `AttestationVerif~` | verifies the attestation of another device |
| `companiondevice` | `CompanionDevice~` | [see below](#sec-catalog-assist) |
| `sensor_privacy` | `SensorPrivacy~` | switches of the camera and the microphone |
| `advanced_protection`, `intrusion_detection` | `AdvancedProtection~`... | hardened mode; log for an investigation |
| `security_state`, `transparency`, `safety_center` | `SecurityState~`... | patch levels, hashes of the binaries, one screen for them |
| `device_identifiers`, `device_lock` | `DeviceIdentifiers`... | serial number; device bought on credit |
| `emergency_affordance` | dump | emergency call button in some countries |
| `tradeinmode` | `TradeInModeService` | limited adb for the resale of a device |
| `android.system.` `virtualizationservice`, `android.system.` `virtualizationmaintenance` | `com.android.virt` | virtual machines |
| `android.system.` `vmtethering.IVmTethering` | | network of the virtual machines |
| `aiseal_system_internal` | `AiSealSystem~` | AI applications in one protected virtual machine |
| `pcc_sandbox`, `pcc_sandbox_native` | `PccSandbox~` | sandbox of the Private Compute Core |

: Users, policy, security {#tbl-catalog-security}

### Network and telephony {#sec-catalog-net}

[Chapters 36](#ch-connectivity) and [45](#ch-telephony).

| Service | Class or process | Role |
|:---------------------------------|:---------------------------------------------|:------------------------------------------|
| `connectivity`, `connectivity_native` | `Connectivity~` | choice of the network |
| `ethernet`, `ipsec` | `EthernetServiceImpl`... | wired network; IPsec tunnels |
| `servicediscovery`, `nearby` | `NsdService`, `NearbyService` | mDNS; discovery of devices |
| `netpolicy`, `netstats`, `network_watchlist` | `NetworkPolicy~`... | restrictions and statistics of traffic |
| `network_management`, `netd`, `android.system.net.netd.INetd/default` | `NetworkManagement~`, `netd` | routes, firewall; the last name for vendor code |
| `dnsresolver`, `netd_listener`, `connmetrics` | `netd`, `system_server` | DNS, and events of it |
| `network_stack`, `tethering` | network stack application | DHCP, network validation; sharing of the connection |
| `network_score`, `pac_proxy` | `NetworkScore~`... | evaluation of networks; automatic proxy |
| `vpn_management`, `vcn_management` | `Vpn~`... | VPN; networks virtualized by an operator |
| `wifi`, `wifip2p`, `wifiscanner` | `WifiServiceImpl`... | Wi-Fi |
| `bluetooth_manager` | `Bluetooth~` | state of Bluetooth; the stack is an application |
| `uwb`, `ranging` | `UwbServiceImpl`... | ultra-wideband; distance with any radio |
| `thread_network`, `ot_daemon` | `ThreadNetwork~`, `ot-daemon` | Thread (home automation) |
| `nfc` | `com.android.nfc` | NFC |
| `secure_element`, `android.se.omapi.` `ISecureElementService/default` | `com.android.se` | access to secure elements |
| `phone`, `iphonesubinfo`, `isms`, `isub`, `ions`, `simphonebook`, `telephony_ims`, `telephony_phone_number` | `com.android.phone` | telephony |
| `carrier_config` | `com.android.phone` | configuration of each operator |
| `telephony.registry`, `telecom`, `imms` | `TelephonyRegistry`... | states of the radio, calls, MMS |

: Network and telephony {#tbl-catalog-net}

### Media, sensors, peripherals {#sec-catalog-media}

[Chapters 33](#ch-audio), [42](#ch-media), [43](#ch-camera), and [46](#ch-sensors).

| Service | Class or process | Role |
|:---------------------------------|:---------------------------------------------|:------------------------------------------|
| `audio` | `AudioService` | volumes, focus, devices |
| `media.audio_flinger`, `media.audio_policy`, `media.aaudio` | `audioserver` | mixing, routing, low latency |
| `android.media.audio.` `IHalAdapterVendorExtension/default` | process of `system_ext` | vendor parameters of the audio HAL |
| `soundtrigger`, `soundtrigger_middleware` | `SoundTrigger~`... | hot word |
| `media.player`, `media.resource_manager`, `media.resource_observer` | `mediaserver` | playback, sharing of the codecs |
| `media.extractor`, `media.metrics` | same names | file formats; statistics |
| `media_session`, `media_router`, `media_communication`, `media_metrics`, `media_resource_monitor` | `MediaSession~`... | which application plays, and where |
| `media_projection` | `MediaProjection~` | screen capture by an application |
| `drm.drmManager` | `drmserver` | old DRM framework |
| `media.camera`, `media.camera.proxy`, `android.frameworks.cameraservice.` `service.ICameraService/default` | `cameraserver`, `CameraServiceProxy` | cameras |
| `sensorservice`, `android.frameworks.` `sensorservice.ISensorManager/default` | `SensorService` (native) | sensors |
| `contexthub` | `ContextHubService` | programs in the sensor processor |
| `location`, `android.frameworks.location.` `altitude.IAltitudeService/default` | `Location~`... | position |
| `usb`, `adb` | `UsbService`, `AdbService` | USB roles and accessories; debugging |
| `serial` | `Serial~` | serial ports, a public API since Android 17 |
| `hid_permission` | `HidPermission~` | access of applications to HID devices |
| `lights`, `consumer_ir` | `LightsService`, `ConsumerIrService` | LEDs; infrared |
| `vibrator_manager`, `external_vibrator_service`, `android.frameworks.vibrator.` `IVibratorControlService/default`, `multisensory_manager` | `Vibrator~`... | vibrations |
| `attention`, `wearable_sensing` | `Attention~`... | "is somebody looking?"; data of a watch or of glasses |
| `speech_recognition`, `voiceinteraction` | `VoiceInteraction`... | recognition; assistant |
| `on_device_intelligence`, `npu` | | language models on the device; sharing of the neural processor |
| `app_function`, `app_interaction` | `AppFunction~`... | functions of applications that an agent can call |

: Media, sensors, peripherals {#tbl-catalog-media}

### Storage, data, updates {#sec-catalog-data}

[Chapters 39](#ch-storage) and [53](#ch-updates).

| Service | Class or process | Role |
|:---------------------------------|:---------------------------------------------|:------------------------------------------|
| `mount` | `Storage~` | volumes, encryption of the users |
| `vold`, `android.system.vold.IVold/default` | `vold` | the daemon below |
| `storagestats`, `diskstats`, `devicestoragemonitor` | `StorageStats~`... | sizes; warning when the space is low |
| `storaged`, `storaged_pri` | `storaged` | wear of the flash memory |
| `file` | `FileService` | long copies and moves for the applications |
| `blob_store` | `BlobStore~` | large data shared by several applications |
| `settings`, `device_config` | `SettingsProvider` | [see below](#sec-catalog-settings) |
| `content` | `ContentService` | [see below](#sec-catalog-content) |
| `backup` | `Backup~` | [see below](#sec-catalog-content) |
| `app_search`, `people` | `AppSearch~`... | search index; conversations |
| `healthconnect` | `HealthConnect~` | health data |
| `contextual_mode` | `ContextualMode~` | Do Not Disturb, bedtime, driving |
| `android.os.UpdateEngineService`, `android.os.UpdateEngineStableService` | `update_engine` | A/B updates |
| `system_update`, `updatelock` | `SystemUpdate~`... | state of an update; "do not restart now" |
| `recovery`, `reboot_readiness` | `RecoverySystem~`... | reboot for an update, at the right time |
| `dynamic_system` | `DynamicSystem~` | second system on the same device |

: Storage, data, updates {#tbl-catalog-data}

### Diagnosis, statistics, privacy {#sec-catalog-diag}

[Chapters 49](#ch-debugging) and [62](#ch-tracing).

| Service | Class or process | Role |
|:---------------------------------|:---------------------------------------------|:------------------------------------------|
| `manager` | `servicemanager` | the list itself |
| `dropbox` | `DropBox~` | reports of crashes in `/data/system/dropbox` |
| `bugreport`, `incident`, `incidentcompanion` | `Bugreport~`, `incidentd` | reports |
| `logcat` | `Logcat~` | consent before an application reads the log |
| `stats`, `statsmanager`, `statscompanion`, `statsbootstrap`, `android.frameworks.stats.IStats/default` | `statsd` and its helpers | metrics |
| `tracing.proxy`, `profiling_service`, `anomaly_detector` | `TracingServiceProxy`... | traces asked by applications, or by an anomaly |
| `protolog`, `protolog_configuration` | `ProtoLogConfiguration`... | compact logs of the window manager |
| `dynamic_instrumentation`, `uprobestats_bridge` | | probes in the code of Java and native processes |
| `cpu_monitor`, `looper_stats`, `binder_calls_stats`, `binder_stats_consumer` | `CpuMonitorService`... | load, slow messages, Binder calls |
| `memtrack.proxy` | | memory of the GPU |
| `runtime`, `system_server_dumper` | dump | versions of the libraries; objects of `system_server` |
| `testharness` | `TestHarnessMode~` | device farms: erase, but keep the adb keys |
| `sdk_sandbox`, `adservices_manager`, `ondevicepersonalization_system_service` | | advertising without identifiers |
| `allowlist` | `AllowlistService` | lists provided by a privileged application |

: Diagnosis, statistics, privacy {#tbl-catalog-diag}

### HALs {#sec-catalog-hal}

All begin with `android.hardware.`; the instance is `/default` when it is not given. [Chapter 26](#ch-hal) explains these names.

| Subject | Interfaces and instances |
|:------------------------|:---------------------------------------------------------------------------------------------------------------------------|
| Audio | `audio.core.IConfig`, `audio.core.IModule/default`, `/bluetooth`, `/r_submix`, `audio.effect.IFactory` |
| Bluetooth | `bluetooth.IBluetoothHci`, `bluetooth.audio.IBluetoothAudioProviderFactory`, `bluetooth.finder.IBluetoothFinder`, `bluetooth.gatt.IBluetoothGatt`, `bluetooth.lmp_event.IBluetoothLmpEvent`, `bluetooth.offload.a2dp.IHciProxy`, `bluetooth.offload.leaudio.IHciProxy`, `bluetooth.ranging.IBluetoothChannelSounding`, `bluetooth.socket.IBluetoothSocket/default`, `/lpp` |
| Media and camera | `media.c2.IComponentStore/default`, `/software` (in `media.swcodec`), `camera.provider.ICameraProvider/internal/0`, `cas.IMediaCasService`, `drm.IDrmFactory/clearkey` |
| Display and input | `graphics.allocator.IAllocator`, `graphics.composer3.IComposer`, `light.ILights`, `vibrator.IVibrator`, `vibrator.IVibratorManager`, `input.processor.IInputProcessor`, `ir.IConsumerIr` |
| Power | `power.IPower`, `power.stats.IPowerStats`, `health.IHealth`, `thermal.IThermal`, `memtrack.IMemtrack`, `npu.IScheduling` |
| Sensors, position, USB | `sensors.ISensors`, `contexthub.IContextHub`, `motioncontext.IMotionContext`, `gnss.IGnss`, `usb.IUsb` |
| Network | `wifi.IWifi`, `nfc.INfc`, `uwb.IUwb`, `threadnetwork.IThreadChip/chip0`, `tetheroffload.IOffload`, `net.nlinterceptor.IInterceptor` |
| Telephony | `radio.config.IRadioConfig`, `radio.data.IRadioData/slot1`, `radio.ims.IRadioIms/slot1`, `radio.ims.media.IImsMedia`, `radio.messaging.IRadioMessaging/slot1`, `radio.modem.IRadioModem/slot1`, `radio.network.IRadioNetwork/slot1`, `radio.sap.ISap/slot1`, `radio.sim.IRadioSim/slot1`, `radio.voice.IRadioVoice/slot1` |
| Keys | `security.keymint.IKeyMintDevice`, `security.keymint.IRemotelyProvisionedComponent/default`, `/avf`, `security.secureclock.ISecureClock`, `security.sharedsecret.ISharedSecret/default`, `/gatekeeper`, `security.secretkeeper.ISecretkeeper/nonsecure`, `security.authgraph.IAuthGraphKeyExchange/nonsecure` |
| Authentication | `gatekeeper.IGatekeeper`, `biometrics.face.IFace`, `biometrics.fingerprint.IFingerprint`, `weaver.IWeaver`, `authsecret.IAuthSecret`, `confirmationui.IConfirmationUI`, `identity.IIdentityCredentialStore`, `secure_element.ISecureElement/eSE1` |
| Boot | `boot.IBootControl`, `oemlock.IOemLock`, `rebootescrow.IRebootEscrow` |

: The HALs of Cuttlefish {#tbl-catalog-hal}

## Notifications {#sec-catalog-notification}

[`NotificationManagerService`]{.idx key="notification!NotificationManagerService"} does not display anything. It receives, verifies, orders, and distributes; SystemUI is one listener among others.

![The path of a notification](figures/ch29-notification.pdf){#fig-catalog-notification width=76%}

An application needs the permission `POST_NOTIFICATIONS` (Android 13) and a *[channel]{.idx key="notification!channel"}* (Android 8) [@android-notifications]. The
channel carries what the user can choose: importance, sound, vibration. The code can create it, but not make it more important again after the user has reduced it. Then come
the limits: 50 notifications for each package, 5 updates per second; beyond, calls are ignored with a line in the log, which explains many "lost" progress
bars.

The *signal extractors* compute the rank. Their list is a resource, `config_notificationSignalExtractors`, whose order matters, since each one uses
the result of the previous ones. An [assistant]{.idx key="notification!assistant"}, an application of the system, may
propose adjustments between the reception and the publication. The *listeners* are applications that the user
has allowed: a watch, a car, or the launcher for its dots.

For an embedded product the interesting cases are two:

- **No status bar.** Notifications are still accepted, and nobody shows them. A foreground service continues to work.
  A [`NotificationListenerService`]{.idx} in the product's application can display the ones that matter, such as "USB drive connected".
- **Nothing must appear.** Lock task mode hides them ([chapter 38](#ch-customizing)); `cmd notification set_dnd none` silences them.

```console
$ adb shell cmd notification post -t Opal opal "Level 77"
$ adb shell dumpsys notification --noredact | grep -A3 com.android.shell
    NotificationRecord(... id=2020 tag=opal importance=3 ...
$ adb shell cmd notification allow_listener org.example.opal/.Listener
```

*Toasts* are in the same service. At most 5 wait for each package, and a toast lasts 2 or 3.5 seconds.

## Settings {#sec-catalog-settings}

`Settings.Global`, `Settings.Secure`, and `Settings.System` look like classes with constants. Behind them is a content
provider, [`SettingsProvider`]{.idx}, that runs in `system_server`. The three tables differ by their owner and their protection:

| Table | For | Who writes | File in `/data/system/users/N/` |
|:-----------------|:--------------------------------|:-------------------------------------------|:--------------------------|
| `global` | the whole device | `WRITE_SECURE_SETTINGS` | `settings_global.xml` (user 0) |
| `secure` | one user | `WRITE_SECURE_SETTINGS` | `settings_secure.xml` |
| `system` | one user, preferences | applications with the app op `WRITE_SETTINGS` | `settings_system.xml` |
| `config` | flags pushed by a server | `WRITE_DEVICE_CONFIG`; the interface is `DeviceConfig` | `settings_config.xml` |

: The tables of SettingsProvider {#tbl-catalog-settings}

The files are binary XML; `abx2xml FILE -` converts them. The provider keeps everything in memory and writes 200 ms after a change, 2 seconds at most. A copy with the
suffix `.fallback` replaces a damaged file.

A read is frequent, and almost never causes a Binder call. Each process keeps the values that it has read, with
a *generation number* in shared memory:

```{.seq caption="Reading a setting" #fig-catalog-settings}
participants: Application, Settings.Global, Shared memory, SettingsProvider
Application -> Settings.Global: getString("opal_level")
Settings.Global -> SettingsProvider: call(GET_global), first time
SettingsProvider --> Settings.Global: value, index in the memory
Application -> Settings.Global: getString("opal_level")
Settings.Global -> Shared memory: same generation?
Settings.Global --> Application: value of the cache
== somebody writes the setting ==
SettingsProvider -> Shared memory: generation + 1
SettingsProvider --> Application: ContentObserver.onChange()
```

What a product does with it:

- **Defaults.** The first values come from `packages/SettingsProvider/res/values/defaults.xml`, which an overlay
  changes. They are read once, when the user is created; on a device that already has data, a new default has no effect. The code to use for
  an update is the list of upgrade steps of the provider (the version is 238 in this build), or the first start of your service.
- **Your own keys.** A key is a string: the service of [chapter 37](#ch-new-service) writes `opal_level` in `global`. Prefix the names. For more than some values,
  use a file of your service: each write rewrites the whole file.
- **Diagnosis.** `settings list global`, `settings put`, `settings delete`; `dumpsys settings` gives the package that wrote each value, and a history of the last operations on debuggable builds.

## Users {#sec-catalog-users}

Android has been a multi-user system since version 4.2 [@aosp-multiuser]. A user is a number, and the UID of a process contains it: `UID = 100000 * user +
application`. `u10_a126` is thus the UID 1010126. Two users have the same APK, but not the same data (`/data/user/10/...`), not the same keys, and
not the same settings. The names of the types begin with `android.os.usertype.`:

| Type | Use |
|:----------------------------------------|:------------------------------------------------------------------|
| `full.SYSTEM` | user 0, who is also the person who uses the device |
| `system.HEADLESS` | user 0 without a person: only system services |
| `full.SECONDARY`, `full.GUEST` | another person; a guest whose data disappear |
| `full.DEDICATED_TASK` | one application, similar to a kiosk; new, hidden API |
| `full.RESTRICTED`, `full.DEMO` | limited copy of the owner; shop |
| `profile.MANAGED`, `profile.PRIVATE`, `profile.CLONE` | work profile, private space, second instance of an application |
| `profile.SUPERVISING`, `profile.COMMUNAL` | parental control; shared data of a tablet at home |

: Types of users {#tbl-catalog-users}

A *full* user occupies the screen; a *[profile]{.idx key="user!profile"}* lives beside its parent and appears in the same launcher. `UserTypeFactory` contains the limits and
default restrictions of each type, and a product changes them in the resource `config_user_types`.

In *headless system user mode* (HSUM), user 0 never has the screen. Cars use it: the first driver is user 10, and the
services continue between two drivers. The build property is `ro.fw.mu.headless_system_user`. The consequence for your service: it runs as user 0, and
`context.startActivity()` or a broadcast to "the user" must name the one in the foreground, `UserHandle.CURRENT`. `UserVisibilityMediator` handles
another case of cars, one user for each display.

For a product with a single function, one user is sufficient; the default of AOSP is `config_multiuserMaximumUsers` = 1.

```console
$ adb shell pm create-user visitor          # Success: created user id 10
$ adb shell am switch-user 10
$ adb shell pm get-max-users
Maximum supported switchable users: 4
$ adb shell am switch-user 0                # the user in front cannot be removed
$ adb shell pm remove-user 10
```

## Device policy {#sec-catalog-policy}

`DevicePolicyManagerService` lets an application, and not the person in front of the screen, decide what the device does. It
is the base of the products managed by a company, and of kiosks [@aosp-device-admin].

- A *[device owner]{.idx key="device policy!device owner"}* controls the whole device. There is only one, and it is set before the first account, during the provisioning (QR code, NFC,
  or `dpm set-device-owner`).
- A *[profile owner]{.idx key="device policy!profile owner"}* controls one user, in general a [work profile]{.idx key="user!work profile"}.
- The old *device administrator* of 2010 can do almost nothing now: lock the screen, erase the device.

Since Android 14, the policies are also open to applications with a [role]{.idx key="role (RoleManager)"} or a permission, thus several administrators can
disagree. `DevicePolicyEngine` keeps the value of each one, and computes one result with a mechanism that depends on the policy:

![Several administrators, one resolved policy](figures/ch29-policy.pdf){#fig-catalog-policy width=92%}

The enforcement is not in this service. A policy becomes a *user restriction* (`no_factory_reset`, `no_usb_file_transfer`, more than eighty in
`UserManager`), a list for the lock task mode, or a state of a package; the service concerned verifies it. This is the reason
why your own service should call `UserManager.hasUserRestriction()` rather than ask who the administrator is.
`dumpsys device_policy` shows the owners and the policies, `dumpsys user` the resulting restrictions. [Chapter
31](#ch-customizing) builds a kiosk with it.

## App ops and roles {#sec-catalog-appops}

A permission answers "may this application do it?". `AppOpsService` answers two others: "at this moment?" and "when did it do it?". Each of the 183
[operations]{.idx key="app ops"} has a mode per application: `allow`, `foreground` (only while it is visible or has a foreground service), `ignore`
(it fails silently), `deny` (exception), and `default` (the permission decides). A service calls `noteOp()` for a short
operation and `startOp()`/`finishOp()` for one that lasts; the green indicator of the camera comes from there. The history is in two SQLite databases of
`/data/system/appops`.

```console
$ adb shell appops get com.android.shell
Uid mode: BODY_SENSORS: foreground
READ_MEDIA_AUDIO: ignore
...
$ adb shell appops set org.example.opal SYSTEM_ALERT_WINDOW allow
$ adb shell appops query-op CAMERA allow
```

A *role* gives a set of permissions and app ops to the application that has a function: browser, telephone, SMS, home,
assistant, and about forty roles of the system without a user interface. `RoleService` and the list, `roles.xml`, are in the
permission module; a product cannot add a role, but it chooses the holders with resources: `config_defaultBrowser`, `config_defaultSms`,
`config_systemGallery`, `config_systemUi`... `cmd role add-role-holder android.app.role.HOME PACKAGE` replaces the launcher in one command.

## Content, accounts, clipboard, backup {#sec-catalog-content}

**[`ContentService`]{.idx}** has two functions. It transmits the notifications of content providers: `notifyChange()` on a URI calls the
observers of this URI and of its descendants, delayed for the applications in the background. And it contains `SyncManager`, the
synchronization of accounts, which has been built on `JobScheduler` since Android 7. `dumpsys content` shows both.

**[`AccountManagerService`]{.idx}** stores accounts and tokens, in one database for each user, inside the encrypted storage
(`/data/system_ce/N/accounts_ce.db`). It knows nothing about protocols: an *authenticator*, a service of an application, does the work. AOSP has
no account type at all, so a product without Google services has an empty list until your application provides an authenticator.

**[`ClipboardService`]{.idx}** was simple in 2014: everybody could read. Now only the application with the focus, the keyboard, and some system
services can; a message announces the access, and the content disappears after one hour. An application that watches the clipboard in the background does not
work any more, whatever its permissions.

**[`BackupManagerService`]{.idx}** saves the data of the applications through a *transport*, a service that gives the destination. There are two mechanisms: key and
value, about every 4 hours, and full, every 24 hours, both while charging. AOSP contains only `LocalTransport`, which writes on the device itself, for tests: without Google's transport, or
yours, **nothing is saved**. A product that has another mechanism removes the feature `android.software.backup`.

```console
$ adb shell bmgr enable true && adb shell bmgr backupnow com.android.shell
$ adb shell bmgr list transports
    com.android.localtransport/.LocalTransport
```

**[`WallpaperManagerService`]{.idx}** binds to a `WallpaperService`, which has its own window at the bottom of the hierarchy. An image is only the case where this service is
the `ImageWallpaper` of SystemUI. The default image is the drawable `default_wallpaper` of the framework, or the file named by `ro.config.wallpaper`. A
buffer of 2696x1348 pixels costs 14 MB: a kiosk sets `config_enableWallpaperService` to `false`, and the service does not start.

## Assistance and companions {#sec-catalog-assist}

**[`AccessibilityManagerService`]{.idx}** gives to an application of the user's choice what no other can have: the contents of all the windows, the events of
the others, and the possibility to act in their place. The events are sent by the `View` classes, the content is read on demand
in the process of the window, and the touch exploration is a filter inserted before the dispatcher ([chapter 34](#ch-windows)). It is
the strongest privilege of the system, so malicious software seeks it. It is also the base of `uiautomator`, and thus of most interface tests: an
interface drawn in OpenGL without accessibility nodes cannot be tested.

**[`AutofillManagerService`]{.idx}** sends the structure of a form to an autofill service and fills the fields with its answer. **`CredentialManagerService`** (Android 14)
is the entry for passkeys, passwords, and federated identity: it asks all the active providers and
shows one selector. AOSP contains neither an autofill service nor a provider of credentials.

**[`CompanionDeviceManagerService`]{.idx}** records the association with a watch, glasses, a car, or a computer, that the user confirms
in one dialog. The application then receives the permissions of the *profile* of the device, and may be started when the device approaches, without
scanning or location. `cmd companiondevice associate` creates an association for tests. **`VirtualDeviceManagerService`** goes further: a computer
or a car, seen as a *virtual device*, has its own displays, inputs, sensors, cameras, and clipboard, and applications run there.

::: exercises
1. Run `examples/29-service-map` on both an ordinary Cuttlefish device and one of another type (television, automotive, or a build of yours). Explain five of the
   differences.
2. Find with `dumpsys --thread` and `dumpsys --clients` the services of `system_server` that have the most clients. What would
   happen if one of them blocked its Binder threads?
3. Write a setting with `settings put global opal_test 1`, then watch `/data/system/users/0/settings_global.xml` with `abx2xml`. How long does the
   write take? What is lost if the power fails before?
4. Create a second user, switch to it, and compare `ps -A -o USER,NAME`, `/data/user`, and `dumpsys activity processes` with user 0. Which processes
   exist twice, and which ones only once?
5. Your service of [chapter 37](#ch-new-service) reads the camera. Which app op should it note, with which UID, and what does
   `dumpsys appops` show afterward?
6. Two administrators set the restriction "no camera" and a different password quality. Look for both policies in
   `PolicyDefinition.java`, and say which mechanism resolves each.
7. For a kiosk that shows one web page, list the services of the tables that are useless. How would you
   remove one of them, and what will break first?
:::
