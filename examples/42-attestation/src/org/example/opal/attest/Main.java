// Main.java - a key that never leaves the secure hardware, and the certificates that prove it.
package org.example.opal.attest;

import android.app.Instrumentation;
import android.os.Bundle;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyInfo;
import android.security.keystore.KeyProperties;
import java.security.Key;
import java.security.KeyFactory;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.KeyStore;
import java.security.Signature;
import java.security.cert.Certificate;
import java.util.Base64;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;

/** Options: -e challenge TEXT, -e strongbox true, -e algorithm ML-DSA-65 (after quantum computers). */
public class Main extends Instrumentation {
    private static final String ALIAS = "opal";
    private final StringBuilder report = new StringBuilder();
    private Bundle arguments;

    @Override
    public void onCreate(Bundle arguments) {
        this.arguments = arguments;
        start();
    }

    @Override
    public void onStart() {
        try {
            KeyStore store = KeyStore.getInstance("AndroidKeyStore");
            store.load(null);
            attested(store);
            if (!arguments.containsKey("algorithm")) measure();
            store.deleteEntry(ALIAS);
            store.deleteEntry(ALIAS + ".aes");
        } catch (Exception e) {
            say("error: " + e);
        }
        Bundle result = new Bundle();
        result.putString(REPORT_KEY_STREAMRESULT, report.toString());
        finish(0, result);
    }

    private void say(String text) {
        report.append(text).append('\n');
    }

    // [snippet:generate]
    /** Create a signature key bound to a challenge, and print its chain of certificates. */
    private void attested(KeyStore store) throws Exception {
        String challenge = arguments.getString("challenge", "opal");  // from the server, random, once
        String algorithm = arguments.getString("algorithm", "EC");
        KeyGenParameterSpec spec =
                new KeyGenParameterSpec.Builder(ALIAS, KeyProperties.PURPOSE_SIGN)
                        .setDigests(algorithm.equals("EC") ? KeyProperties.DIGEST_SHA256
                                : KeyProperties.DIGEST_NONE)
                        .setAttestationChallenge(challenge.getBytes())
                        .setIsStrongBoxBacked("true".equals(arguments.getString("strongbox")))
                        .build();
        KeyPairGenerator generator = KeyPairGenerator.getInstance(algorithm, "AndroidKeyStore");
        generator.initialize(spec);
        long start = System.nanoTime();
        KeyPair pair = generator.generateKeyPair();
        say("generated in " + (System.nanoTime() - start) / 1000000 + " ms");
        KeyInfo info = KeyFactory.getInstance(pair.getPrivate().getAlgorithm(), "AndroidKeyStore")
                .getKeySpec(pair.getPrivate(), KeyInfo.class);
        say("security level: " + level(info.getSecurityLevel()));
        say("the bytes of the private key: " + pair.getPrivate().getEncoded());
        for (Certificate certificate : store.getCertificateChain(ALIAS)) {
            say("-----BEGIN CERTIFICATE-----\n"
                    + Base64.getMimeEncoder(64, new byte[] {'\n'}).encodeToString(certificate.getEncoded())
                    + "\n-----END CERTIFICATE-----");
        }
    }
    // [/snippet]

    /** The name of a security level. */
    private static String level(int value) {
        return switch (value) {
            case KeyProperties.SECURITY_LEVEL_SOFTWARE -> "software";
            case KeyProperties.SECURITY_LEVEL_TRUSTED_ENVIRONMENT -> "trusted environment";
            case KeyProperties.SECURITY_LEVEL_STRONGBOX -> "StrongBox";
            default -> "unknown " + value;
        };
    }

    // [snippet:measure]
    /** The price of a call to the secure hardware: signatures, then AES-GCM on 1 KB. */
    private void measure() throws Exception {
        KeyStore store = KeyStore.getInstance("AndroidKeyStore");
        store.load(null);
        Key key = store.getKey(ALIAS, null);
        byte[] data = new byte[1024];
        long start = System.nanoTime();
        for (int i = 0; i < 50; i++) {
            Signature signature = Signature.getInstance("SHA256withECDSA");
            signature.initSign((java.security.PrivateKey) key);
            signature.update(data);
            signature.sign();
        }
        say("ECDSA in KeyMint: " + (System.nanoTime() - start) / 50000 + " us");
        KeyGenerator generator = KeyGenerator.getInstance("AES", "AndroidKeyStore");
        generator.init(new KeyGenParameterSpec.Builder(ALIAS + ".aes", KeyProperties.PURPOSE_ENCRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE).build());
        say("AES-GCM of 1 KB in KeyMint: " + aes(generator.generateKey(), data) + " us");
        KeyGenerator local = KeyGenerator.getInstance("AES");
        local.init(256);
        say("AES-GCM of 1 KB in the process: " + aes(local.generateKey(), data) + " us");
    }

    /** Mean time of an encryption, in microseconds. */
    private static long aes(SecretKey key, byte[] data) throws Exception {
        long start = 0;
        for (int i = -10; i < 50; i++) {  // the first ten are not measured
            if (i == 0) start = System.nanoTime();
            Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
            cipher.init(Cipher.ENCRYPT_MODE, key);
            cipher.doFinal(data);
        }
        return (System.nanoTime() - start) / 50000;
    }
    // [/snippet]
}
