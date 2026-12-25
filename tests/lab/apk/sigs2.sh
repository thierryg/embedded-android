#!/bin/bash
# sigs2.sh - sign and verify APKs with minimum SDK 24, v4 signature and hybrid post-quantum signers
./as.sh sign --min-sdk-version 24 --key k0.pk8 --cert k0.x509.pem --next-signer --key k1.pk8 --cert k1.x509.pem --lineage k0-k1.lineage --stamp-signer --key stamp.pk8 --cert stamp.x509.pem --out all.apk in.apk
./as.sh verify --min-sdk-version 24 -v --v4-signature-file all.apk.idsig all.apk | head -12; unzip -l all.apk
cat all.idsig 2>/dev/null
# hybrid: K0 -> (C1, PQ1)
./as.sh rotate --out c.lineage --old-signer --key k0.pk8 --cert k0.x509.pem --set-rollback true --new-signer --key c1.pk8 --cert c1.x509.pem || echo E1
./as.sh rotate --out p.lineage --old-signer --key k0.pk8 --cert k0.x509.pem --set-rollback true --new-signer --key pq1.pk8 --cert pq1.x509.pem || echo E2
./as.sh sign --key k0.pk8 --cert k0.x509.pem --next-signer --hybrid-signer-role classical --key c1.pk8 --cert c1.x509.pem --signer-lineage c.lineage --next-signer --hybrid-signer-role pqc --key pq1.pk8 --cert pq1.x509.pem --signer-lineage p.lineage --out hybrid.apk in.apk
./as.sh verify -v --print-certs hybrid.apk | grep -v "MD5\|SHA-1"
ls -l hybrid.apk* all.apk* c.lineage p.lineage k0-k1.lineage
