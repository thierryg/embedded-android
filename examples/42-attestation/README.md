# 42-attestation: a key in the secure hardware, and its certificates

| File        | What it does                                                                        |
|:------------|:------------------------------------------------------------------------------------|
| `src/`      | an application that creates keys in Keystore, measures them, and prints the chain   |
| `attest.py` | reads the chain: signatures, level of security, properties of the key, boot state   |
| `attest.sh` | the same in bash, with `openssl asn1parse`                                          |

    make && . ../lib.sh && install_apk bin/opalattest.apk
    sh_user am instrument -w -e challenge 1f7c org.example.opal.attest/.Main > chain.txt
    ./attest.py chain.txt
    make check

Options of the application: `-e strongbox true`, `-e algorithm ML-DSA-65`. The virtual device has a
KeyMint in software that pretends to be a TEE, and test certificates: "Google Test LLC" in the chain.
The digest of the root of trust is the one that `../42-avb/vbmeta-digest.py` computes from the images.
