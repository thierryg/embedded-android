#!/bin/bash
# sigs.sh - create test keys, then sign an APK with key rotation lineage and source stamp using apksigner
set -e
key() { openssl req -x509 -newkey $2 ${3:+-pkeyopt $3} -nodes -keyout $1.pem -out $1.x509.pem -days 9000 -subj "/CN=$1 of the examples" 2>/dev/null; openssl pkcs8 -topk8 -nocrypt -outform DER -in $1.pem -out $1.pk8; }
openssl version
key k0 ec ec_paramgen_curve:P-256; key k1 ec ec_paramgen_curve:P-256; key stamp rsa:2048; key c1 ec ec_paramgen_curve:P-256; key pq1 ml-dsa-65
ls -l *.pk8 *.x509.pem
./as.sh rotate --out k0-k1.lineage --old-signer --key k0.pk8 --cert k0.x509.pem --new-signer --key k1.pk8 --cert k1.x509.pem
./as.sh lineage --in k0-k1.lineage --print-certs -v
./as.sh sign --v1-signing-enabled true --key k0.pk8 --cert k0.x509.pem --next-signer --key k1.pk8 --cert k1.x509.pem --lineage k0-k1.lineage --stamp-signer --key stamp.pk8 --cert stamp.x509.pem --out rotated.apk in.apk
./as.sh verify --print-certs -v rotated.apk; ls -l rotated.apk*
