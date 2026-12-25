# Keys, Verified Boot, and Secure Hardware {#ch-keys}

Everything in the three chapters before this one can be reduced to a few keys. A signature decides which code may run,
which update is accepted, which application is "the platform"; other keys, which no human has ever seen, encrypt the data of the
user. This chapter follows them all: who holds each key, how Verified Boot uses them, how to sign a product, what the
secure hardware does, how a server can check a device from a distance, and why a stolen phone does not give its files.

::: {.history title="From the 2014 course"}
The course had one slide on this subject: `keystore`, a daemon that "stores key-value pairs" and the keys of the Wi-Fi and VPN networks. Verified Boot, new in
Android 4.4, was not mentioned. The security of a product was then the choice of the manufacturer; today the CDD requires most of the mechanisms of this chapter.
:::

## The keys of a product {#sec-keys-who}

![Each private key has one public half somewhere on the device](figures/ch42-trust.pdf){#fig-keys-trust width=98%}

| Key | If it is lost | If it leaks |
|:--------------------|:---------------------------------------------|:---------------------------------------------|
| of the SoC | no new bootloader, ever | the attacker controls the device from its first instruction |
| AVB of the product | no new `vbmeta`: no system update | modified systems start with a *green* state |
| AVB of a chained partition | replaced in the next `vbmeta` | the same, for this partition; replaced in the next `vbmeta` |
| `releasekey` (OTA) | no update, unless another certificate is already in `otacerts.zip` | false updates, still stopped by AVB |
| `platform` | the applications of the platform cannot be updated | any application gets the `signature` permissions |
| of an APEX | this module cannot be updated, except with the system | false modules |
| of an application | no update of this application | false updates of it |

: What the loss of a key costs {#tbl-keys-loss}

The right column explains why these are *different* keys, and the middle one why they must have copies. The table also says where to put the effort: the two first
lines cannot be repaired on devices that are already sold.

AOSP contains test keys for each role, with their private halves. They are public: a device signed with them has no
security at all, although everything looks right. The most frequent of all errors is therefore to ship them. Look for them:

```console
$ getprop ro.build.tags                                  # test-keys, dev-keys, or release-keys
test-keys
$ avbtool info_image --image vbmeta.img | grep sha1      # 2597c218...: the test key of AVB
Public key (sha1):        2597c218aae470a130f61162feaae70afd97f011
```

`check_target_files_signatures` does this search for all the packages of a target-files archive.

## Verified Boot by hand {#sec-keys-avb}

[Chapter 17](#sec-boot-avb) explains what the bootloader does, [chapter 13](#sec-images-avb) the format of `vbmeta`. Here is the other side: the
manufacturer. The example `42-avb` builds a small product with two partitions and `avbtool`, a program without dependency that
you find in `external/avb`. First the keys:

```{.bash include="42-avb/avb-lab.sh" snippet="keys"}
```

The bootloader does not contain a certificate, only the [public key]{.idx key="AVB!public key"} in the format that `extract_public_key` writes: the modulus, and two
values computed in advance, that make the verification faster for a small processor.

```{.bash include="42-avb/avb-lab.sh" snippet="sign"}
```

- `add_hash_footer` hashes the image and adds a `vbmeta` structure and a footer at the end of the partition. The bootloader
  reads the complete partition before using it.
- `add_hashtree_footer` adds a tree of hashes ([dm-verity]{.idx}). Only the root is signed.
- `make_vbmeta_image` creates the structure that the bootloader verifies first. It copies the descriptor of `system`, but for `boot` it
  contains only a [chain descriptor]{.idx key="AVB!chain descriptor"}: "this partition is signed by *that* key". The kernel team can thus publish a new `boot`
  without the key of the product.

The verification has the same two steps:

```{.bash include="42-avb/avb-lab.sh" snippet="verify"}
```

And now, the attacks:

```console
== one byte of boot changes
sha256 digest of boot.img does not match digest in descriptor
== one byte of system changes
hashtree of system.img does not match descriptor
== somebody signs boot again, with another key
boot: Successfully verified chain partition descriptor matches expected data
avbtool: Embedded public key does not match given key.
```

In the last case, the image is perfectly signed: by somebody else. That is all the value of the chain. Note a trap of the tool: `verify_image --follow_chain_partitions` checks
the chained images with the key given for the *first* one. Verify each with its own.

In a product, the build runs these commands. You give it the keys:

```{.make include="42-avb/aosp/device/example/opal/BoardConfig-avb.mk" snippet="board"}
```

### One number for a complete system {#sec-keys-digest}

The bootloader gives to Android the [digest]{.idx key="AVB!vbmeta digest"} of all the `vbmeta` structures that it has verified. Since they
contain the hash of every partition, this number identifies the complete software. `vbmeta-digest.py` computes it from the images of a release:

```{.python include="42-avb/vbmeta-digest.py" snippet="digest"}
```

```console
$ ./vbmeta-digest.py $AA_WORK/cvd
  9920 vbmeta
  2432 boot
  ...
a894fe3e50c464588587b71d963d41cae61ff1d5711e3f63192036a99523dc92
$ adb shell getprop ro.boot.vbmeta.digest
a894fe3e50c464588587b71d963d41cae61ff1d5711e3f63192036a99523dc92
```

A property proves nothing: a modified system can answer what it wants. But the same number will come back [below](#sec-keys-attestation), signed by the secure
hardware. Archive the digest of each release.

## Locked, unlocked, old, and damaged {#sec-keys-state}

**The lock.** `fastboot flashing lock` puts the bootloader in the only state in which all this protects somebody. The state is stored where Android cannot write it, and each change erases `/data`. The
colors are described [in chapter 11](#tbl-boot-avb-states). A product that has no reason to be opened leaves the factory locked, with the option `get_unlock_ability` at 0; a product for developers can accept [the
key of its owner]{.idx key="Verified Boot!custom key"}, installed with `fastboot flash avb_custom_key`: the state is then *yellow*, and the attestation contains this key.

**The age.** A signature stays valid forever, with the vulnerabilities of that time. The [rollback index]{.idx key="AVB!rollback index"} is a number that must
never decrease; the bootloader compares it with a counter in memory that nobody can rewind (RPMB of an eMMC or UFS, for example). AOSP uses the date of the security patch: `1796428800` is 5 December 2026. The
counter advances only after the new version has [started correctly](#sec-updates-slots), otherwise the old slot would become unusable.
Each chained partition has its own counter, its *rollback index location*: number 0 to 5 on our device.

**The damage.** What happens when a block changes *after* the start? `verity.sh` writes random bytes over a part of `/product`, on the second virtual device, while Android runs:

```{.bash include="42-avb/verity.sh" snippet="damage"}
```

```console
== one block
[   27.777089] device-mapper: verity-fec: 254:0: FEC 16384: corrected 4078 errors
== 4000 blocks
sys.boot.reason reboot,dm-verity_device_corrupted
```

For *one* block, nobody notices: the images contain an [error correction code]{.idx key="dm-verity!forward error correction"} (Reed-Solomon, 2 bytes for 253), and the kernel recomputes the 4078 bytes that differ. (18 of the 4096 random
bytes were right by chance.) This saves devices whose flash memory ages. For 4000 blocks in a row, the correction is impossible. The kernel does not return the data, it restarts the device, and `sys.boot.reason` keeps the cause. Send this
property to your server: it is the first symptom of a failing flash memory. The [error modes](#sec-boot-verity-errors) say what the bootloader may do next.

## Signing the release {#sec-keys-release}

The build signs everything with the test keys, on purpose: a build machine should not hold any other. The release is signed afterwards, on another machine, from the
[target-files]{.idx} archive ([chapter 10](#ch-build)):

```console
$ sign_target_files_apks -o --default_key_mappings /safe/keys \
    --avb_vbmeta_key /safe/avb/product.pem --avb_vbmeta_algorithm SHA256_RSA4096 \
    --avb_boot_key /safe/avb/boot.pem --avb_boot_algorithm SHA256_RSA4096 \
    --extra_apex_payload_key com.example.opal.apex=/safe/apex/opal.pem \
    opal-target_files.zip signed-target_files.zip
$ img_from_target_files signed-target_files.zip signed-img.zip
$ ota_from_target_files -k /safe/keys/releasekey signed-target_files.zip ota.zip
```

[`sign_target_files_apks`]{.idx} opens each partition, signs each APK and APEX again with the key that corresponds to its test key (`testkey` becomes `releasekey`,
`platform` becomes `platform`...), replaces the certificates in `mac_permissions.xml` and `otacerts.zip`, changes `test-keys` into `release-keys` in the properties, rebuilds the images, and
signs the `vbmeta` ones. We did not run it: it needs the archive of a complete build, and most of its result is what you saw in the small.

The keys of the platform are created with `development/tools/make_key`: `releasekey`, `platform`, `shared`, `media`, `networkstack`, `bluetooth`, `sdk_sandbox`, and `nfc`, the
eight pairs of `build/make/target/product/security`. The documentation page still creates five of them [@aosp-sign-builds].

### Where the private keys live {#sec-keys-custody}

A file on the laptop of a developer is a test key with a nicer name. In increasing order of price and safety:

1. An encrypted disk, two copies in two buildings, a signing machine without a network. Enough for a small product, if the procedure is written and somebody other than the author has tried it.
2. A signing service in the build system, which signs only the archives of the release branch, and records who asked. The archives leave the
   build machines; the keys never travel.
3. A hardware security module (HSM). The tools expect files, but have hooks: `--signing_helper` of `avbtool`, `--payload_signer` for OTA, `--signing_helper_with_files`, and the PKCS#11 support of `apksigner`. The script
   of [chapter 54](#sec-ota-package) shows the principle: the hash goes out, the signature comes back.

Whatever you choose: one key per role and per product line; a written ceremony with two persons for the AVB key; a test, each year, that the
copies can sign.

### Changing a key {#sec-keys-rotation}

| Key | How |
|:----------------|:-----------------------------------------------------------------------------------|
| application | [APK signature v3]{.idx key="APK signature!v3 and rotation"}: the old key signs the new one; `apksigner rotate` |
| `platform` | the same, but each application of the platform, and the policy of `sharedUserId`, must follow: plan it for a new product |
| OTA | first an update that contains *both* certificates in `otacerts.zip` (`PRODUCT_EXTRA_OTA_KEYS`), then sign with the new one |
| chained AVB key | a new public key in the descriptor of `vbmeta`: one update |
| AVB of the product | only with a new bootloader that contains both; often impossible |

: Rotation of the keys {#tbl-keys-rotation}

## Keystore and KeyMint {#sec-keys-keystore}

The keys of the *applications* and of the user follow another principle: the private half is created in the device and never leaves a
place where Android itself cannot read it.

```{.seq caption="A signature with a key that needs a fingerprint" #fig-keys-seq}
participants: App, system_server, Sensor (TEE), keystore2, KeyMint (TEE)
App -> keystore2: createOperation(alias, SIGN)
keystore2 -> KeyMint (TEE): begin(encrypted blob)
KeyMint (TEE) --> App: challenge
App -> system_server: BiometricPrompt(challenge)
system_server -> Sensor (TEE): authenticate(challenge)
Sensor (TEE) --> system_server: HardwareAuthToken (HMAC)
system_server -> keystore2: addAuthToken()
App -> keystore2: finish(data)
keystore2 -> KeyMint (TEE): data + token
KeyMint (TEE): checks the HMAC and the challenge, signs
KeyMint (TEE) --> App: signature
```

[`keystore2`]{.idx key="Keystore!keystore2"} is a daemon in Rust. Its database, `/data/misc/keystore/persistent.sqlite`, contains the names of the keys, their owners, and *blobs*. A blob is
the key encrypted by [KeyMint]{.idx}, with the rules of its use inside: algorithm, purpose, digests, "only after an authentication", "only when the device is unlocked". The daemon cannot open it. A thief
who copies the database gets nothing, since the blob is bound to the chip, and to the root of trust: the state of the bootloader, its key, and the versions of the system.

KeyMint is a HAL, whose real work is done in an isolated environment. Three levels exist, and an application can ask
which one it got:

| | Software | TEE | StrongBox |
|:-----------------|:-----------------|:-------------------------------|:-------------------------------|
| Where | a process | secure world of the same processor (Trusty, OP-TEE, QSEE) | a separate chip, or an isolated core |
| Resists | applications | the kernel and root | also physical attacks: power, light, probing |
| Speed | | about a millisecond per call, plus the algorithm | slower, few operations at a time |
| Mandatory | never in a product | with a secure lock screen (CDD 9.11) | recommended |

: The levels of security of a key {#tbl-keys-levels}

The application of the example `42-attestation` creates a key and prints its level:

```{.java include="42-attestation/src/org/example/opal/attest/Main.java" snippet="generate"}
```

```console
generated in 24 ms
security level: trusted environment
the bytes of the private key: null
ECDSA in KeyMint: 1274 us
AES-GCM of 1 KB in KeyMint: 1017 us
AES-GCM of 1 KB in the process: 13 us
```

(On this virtual device, the "trusted environment" is a program of the host.) Each operation costs at least two Binder calls, and the passage to
the other world. So do not encrypt a file with a Keystore key: encrypt it with an ordinary AES key, and only this key with the one of Keystore ([envelope encryption]{.idx}).

With Android 17, KeyMint reached version 5, and signs with [ML-DSA]{.idx key="KeyMint!ML-DSA"}, an algorithm that a quantum computer should not break. The
TEE must implement it; StrongBox does not. Our program does it with `-e algorithm ML-DSA-65`.

A native daemon has the same service: the AIDL interface `android.system.keystore2.IKeystoreService/default`, with its keys in a
[namespace]{.idx key="Keystore!namespace"} of the SELinux domain, declared in `keystore2_key_contexts`. This is the right place for the identity of an `opal` that
talks to a server.

## Attestation: proof at a distance {#sec-keys-attestation}

A server receives a public key, and somebody who says "it is in the secure hardware of an official device". [Key attestation]{.idx key="attestation"} is the
proof. If the key is created with a *challenge*, KeyMint signs a certificate for it, with an extension that describes the key and the device. `attest.py` reads it:

```console
$ ./attest.py chain.txt
1 subject=CN=Android Keystore Key, notAfter=2048-01-01 00:00:00Z
2 subject=O=TEE, CN=d0bd3347e993af22884bc0173ca94990, notAfter=2027-01-07 16:26:40Z
3 subject=CN=Droid Unregistered Device CA, O=Google Test LLC, notAfter=2027-03-03 20:45:11Z
signatures: valid up to the last certificate
attestation version 500, trusted environment; KeyMint version 500, trusted environment
challenge: 1f7c-opal
enforced by Keystore:
    created             2026-12-24 18:20:57 UTC
    application         org.example.opal.attest, version 0
                        signer 69fb4ccc670d16ea08ea44ef08d919cf60823a2b51a9e26ce6c29d898b2d8b72
    modules hash        10912b9da4e55ed7a7c58b4dd130bc7d2d761fc32c9a9cba93f9f59bd01f6f66
enforced by the secure hardware:
    purpose             sign
    algorithm           EC
    ...
    origin              generated in the device
    root of trust       bootloader unlocked, unverified (orange)
                        key    0000000000000000000000000000000000000000000000000000000000000000
                        digest a894fe3e50c464588587b71d963d41cae61ff1d5711e3f63192036a99523dc92
    os version          17.0.0
    os patch            202612
```

Here is our digest again, `a894fe3e...`, no longer in a property but in a certificate. The device tells the truth, even when it
is not to its advantage: unlocked, state orange. (`modules hash` covers the [modules](#ch-apex), which `vbmeta` does not.)

The program needs only an ASN.1 reader, and a table of tags:

```{.python include="42-attestation/attest.py" snippet="der"}
```

What a server must verify, in this order [@android-attestation]:

1. Each certificate signs the previous one, and the last is one of the *roots published by Google*, or yours: never the one that the device sends.
2. No certificate is in the revocation list, `https://android.googleapis.com/attestation/status`.
3. The challenge is the one that this server created for this session, and it was never used.
4. `attestationSecurityLevel` is TEE or StrongBox.
5. The root of trust: *locked*, *verified*, and the digest in the list of your releases.
6. The patch levels are recent enough; the application, its signer, and the version are expected ones.
7. The properties of the key are in the part enforced by the *hardware*; the other part is only as reliable as Android.

This is how a fleet of `opal` devices should enroll: without a password in the image, without a list of serial numbers.

### Where the certificate comes from {#sec-keys-rkp}

In the first devices, a certificate was installed in the factory, the same for at least 100,000 devices, to protect the privacy of the owners. When one leaked, all were revoked together. With
[Remote Key Provisioning]{.idx key="attestation!RKP"} (RKP), nothing is installed: the factory only records the *public* key of the chip. The module `rkpd` asks for certificates that live a few
weeks, and Keystore gives a different one to each application. It is the only method for devices launched with Android 16 [@android-attestation].

The chip identifies itself by [DICE]{.idx}: a chain in which each stage of the boot, from the ROM, measures the next one, and derives a key for it. The certificates
above show the result: the second is valid for 16 days, and its issuer, "Unregistered Device CA" of "Google Test LLC", is the one that a test server gives to a virtual
device that no factory has registered.

```console
# getprop remote_provisioning.hostname
preprod-remoteprovisioning.googleapis.com
# cmd remote_provisioning list
default
avf
```

`avf` is the second client: the virtual machines of [chapter 52](#ch-avf). A manufacturer without Google services can run its own server, with the property above, or use the
option of KeyMint for keys installed in the factory; the roots are then its own.

## From the lock screen to the keys {#sec-keys-lock}

A PIN of four digits has 10,000 values. No algorithm makes it strong; only the *number of tries* can. So the PIN is never enough to compute a key: a piece of hardware,
which counts, must add its part.

| Component | Role |
|:------------------|:---------------------------------------------------------------------------------|
| [Synthetic password]{.idx key="synthetic password"} | a random secret of `system_server`, one per user, from which everything of this user derives. A new PIN encrypts it again; it does not change |
| [Weaver]{.idx} | secure chip with numbered slots: gives a value in exchange for the right key, and waits longer and longer after each error |
| [Gatekeeper]{.idx} | the older solution, in the TEE: verifies a password, and signs an authentication token |
| `HardwareAuthToken` | "the user N was here at that time", with an HMAC whose key is shared by Gatekeeper, the fingerprint sensor, and KeyMint |
| Biometrics | release a key that is *already* loaded, or sign a token. After a restart, only the PIN works |

: Between the finger and the key {#tbl-keys-lock}

[Biometric]{.idx key="biometrics"} sensors have three classes, by their rate of acceptance of fakes. Only class 3 (*strong*) can authorize a Keystore key. The template of the finger stays in the TEE of
the sensor: neither Android nor the application see it.

Android 17 adds a limiter in `system_server` (`SoftwareRateLimiter.java`), in front of the hardware. It does not count the same wrong PIN twice, and slows down strongly:

| Wrong tries | Wait | Wrong tries | Wait | Wrong tries | Wait |
|-------------:|:----------------|-------------:|:----------------|-------------:|:----------------|
| 5 | 1 minute | 9 | 90 minutes | 13 | 4 days |
| 6 | 5 minutes | 10 | 4 hours | 15 | 41 days |
| 7 | 15 minutes | 11 | 12 hours | 17 | 1 year |
| 8 | 30 minutes | 12 | 36 hours | 19 | 9 years |

: Wait after each number of *different* wrong tries, Android 17 {#tbl-keys-throttle}

The example `42-locked` sets a PIN on the second device and tries others:

```{.bash include="42-locked/locked.sh" snippet="tries"}
```

```console
Pin set to '7391'
60 0000000000000000.e0            the synthetic password for escrow tokens
58 0000000000000000.handle        handle of this password in Gatekeeper
122 1fef15361ca27f34.spblob       the synthetic password, encrypted
35 1fef15361ca27f34.pwd           type of the credential, salt
5 1fef15361ca27f34.weaver         number of the slot in Weaver
1111: Old password '1111' didn't match
1111: Old password '1111' didn't match
2222: Old password '2222' didn't match
3333: Old password '3333' didn't match
4444: Old password '4444' didn't match
5555: Request throttled
6666: Request throttled
7391: Request throttled
7391 after a minute: Lock credential verified successfully
```

(The comments are ours.) The second `1111` is not counted: `5555` is the fifth *different* error, and its answer already contains the wait of one minute. Then even the correct PIN is refused, without a question to the
hardware: otherwise the answer would tell the thief that he has found it.

## The encryption of `/data` {#sec-keys-storage}

Two layers cover the partition, with the keys of the [figure](#fig-keys-storage):

- [File-based encryption]{.idx key="encryption!file-based (FBE)"} (FBE) by the file system, `fscrypt`, with a key per user and per *kind* of storage. [DE]{.idx key="encryption!DE storage"} (device encrypted) is available as soon as the device starts: alarms,
  telephony, `/data/system`. [CE]{.idx key="encryption!CE storage"} (credential encrypted) needs the first unlock: everything else, and the default for applications.
- [Metadata encryption]{.idx key="encryption!metadata"} by the device mapper, target `dm-default-key`, for each block that FBE leaves in clear: sizes, dates, permissions, layout.

![Which secret protects which data](figures/ch42-storage.pdf){#fig-keys-storage width=95%}

`key-files.sh` finds the keys of our device, encrypted, and says by what:

```console
$ ./key-files.sh
/metadata/vold/metadata_encryption/key: 92 bytes, encrypted by KeyMint, and 16384 random bytes
/data/unencrypted/key: 92 bytes, encrypted by KeyMint, and 16384 random bytes
/data/misc/vold/user_keys/de/0: 92 bytes, encrypted by KeyMint, and 16384 random bytes
/data/misc/vold/user_keys/ce/0/current: 92 bytes, encrypted by synthetic password of the user
== userdata, in the device mapper (the key is hidden)
0-16777216: default-key, aes-xts-plain64 - 0 253:11 0 3 allow_discards sector_size:4096 ...
```

92 bytes are a key of 64 bytes, a nonce, and an authentication tag. The first three open without the user, on this chip and with this system. The fourth needs the synthetic password, thus the PIN. The random bytes serve the
opposite purpose, to *forget*: flash memory keeps old copies of a small file, but to destroy one of the 16,384 bytes is enough to lose the key. A factory reset destroys keys, not data; that is why
it takes seconds.

After a restart, before the first unlock ([Direct Boot]{.idx}), the script `locked.sh` looks at the two storages:

```console
== after a restart, before the first unlock
RUNNING_LOCKED
DE: android android.camera.extensions.impl.service android.cuttlefish.overlay
CE: -5yY0wAAAADyRA8-4i7kGplo8FNY8Z-nQ6073__1AU3u3p7jYUCLqQ -7C_EQAAAADD86PXUhyYm6lJHW8t...
ls: /data/user/0/com.android.settings: No such file or directory
```

The same directory, `/data/user/0`, contained names of packages before the restart. Root sees the entries, but not their names, and cannot open one. The key is not in the kernel, and nobody on the device can compute it without the PIN. After
`locksettings verify --old 7391`, the state becomes `RUNNING_UNLOCKED` and the names are back.

An application that must work in this state declares its components `android:directBootAware="true"`, receives `LOCKED_BOOT_COMPLETED`, and stores only the necessary with
`createDeviceProtectedStorageContext()` ([chapter 20](#ch-bootcomplete)). For an `opal` without a screen or a PIN, CE is unlocked at the boot, with an empty credential: the encryption then protects only against somebody who
removes the flash chip, not against somebody who steals the device.

### Inline encryption and wrapped keys {#sec-keys-wrapped}

Who encrypts? With the option `inlinecrypt`, the controller of the UFS or eMMC does it while it transfers: no cost for the processor. Without it, the processor
does, with its AES instructions; for the small ones that have none, `fscrypt` offers Adiantum. The choice is one field of the `fstab`:

    fileencryption=aes-256-xts:aes-256-hctr2:inlinecrypt_optimized

In all these cases, the key is in the RAM of the kernel, where a cold boot attack or a bug may read it. [Hardware-wrapped keys]{.idx key="encryption!hardware-wrapped keys"} (option
`wrappedkey` or `wrappedkey_v0`) remove it from there: KeyMint and the controller share a secret, the kernel handles only a key encrypted for *this* boot, and the
controller opens it itself. The SoC must support it completely [@aosp-wrapped-keys].

| Attack | Stopped by |
|:------------------------------------------|:----------------------------------------------------------------|
| read the flash chip | FBE and metadata encryption |
| try all the PINs | Weaver or Gatekeeper |
| install a modified system to try faster | Verified Boot; keys bound to the root of trust; unlocking erases |
| install an *old* official system | rollback index; keys bound to the versions |
| put an old copy of `/data` back | nothing in general; KeyMint for keys with `ROLLBACK_RESISTANCE`, Weaver for the counters |
| read the RAM of a running device | wrapped keys, partly |
| use the running, unlocked device | nothing of this chapter: permissions, SELinux, the attention of the owner |

: What each mechanism stops {#tbl-keys-attacks}

::: exercises
1. Which keys of [the first table](#tbl-keys-loss) does your present product have? Who could sign an update tomorrow if one given person were absent?
2. With `avb-lab.sh` as a start, give a rollback index to `boot` that is older than the one of `vbmeta`. Does `verify_image` complain? Who should?
3. Compute the digest of the images of two builds that differ only by one application. Which structures changed?
4. Write the policy of an enrollment server for `opal`: for each line of the output of `attest.py`, accept, refuse, or ignore.
5. Why does KeyMint give a challenge at `begin()` for a key that requires an authentication for each use, while a key with a timeout does not need one?
6. An application encrypts 200 MB of video with an AES key of Keystore, in pieces of 1 KB. Estimate the time from the measures of this chapter. Propose a better design.
7. A user changes the PIN. Which files of `/data/system_de/0/spblob` and of `/data/misc/vold` change? Verify on a virtual device.
8. Your device has no secure element, and a TEE with KeyMint and Gatekeeper. What does it lose compared with [the attack table](#tbl-keys-attacks)?
:::
