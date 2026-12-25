#!/bin/bash
# mkbad.sh - packages that the device must refuse
# Environment: REPO is the directory of the repository, AA_WORK the working directory of the examples.
: "${REPO:?}" "${AA_WORK:?}"
set -eu
G=$AA_WORK/g44
export PATH=$G/otatools/bin:$PATH
cd "$G/otatools"
parts="system_dlkm vbmeta_system_dlkm"
gen() { local out=$1; shift; ota_from_target_files --skip_compatibility_check --partial "$parts" "$@" "$G/$out" > "$G/mk-$out.log" 2>&1 || { tail -5 "$G/mk-$out.log"; return 1; }; ls -l "$G/$out" | awk '{print $5,$9}'; }
key=build/make/target/product/security/testkey
# 1. incremental made from another source (version 2 instead of version 1)
gen ota-wrongsource.zip -k $key --override_timestamp -i "$G/tf2" "$G/tf1"
# 2. signed by a key that the device does not know
mkdir -p "$G/otherkey"
[ -f "$G/otherkey/other.pk8" ] || {
  openssl genrsa -out "$G/otherkey/other.pem" 2048 2>/dev/null
  openssl pkcs8 -topk8 -inform PEM -outform DER -in "$G/otherkey/other.pem" -out "$G/otherkey/other.pk8" -nocrypt
  openssl req -new -x509 -key "$G/otherkey/other.pem" -out "$G/otherkey/other.x509.pem" -days 3650 -subj "/O=Opal/CN=Unknown key"
}
gen ota-wrongkey.zip -k "$G/otherkey/other" "$G/tf2"
# 3. older than the running system (date of the system one day before)
[ -d "$G/tf0" ] || cp -r "$G/tf1" "$G/tf0"
grep -l 'build.date.utc=1796846935' "$G"/tf0/*/build.prop "$G"/tf0/*/etc/build.prop 2>/dev/null | while read -r f; do sed -i 's/build.date.utc=1796846935/build.date.utc=1796760535/' "$f"; done
gen ota-old.zip -k $key "$G/tf0"
gen ota-downgrade.zip -k $key --downgrade -i "$G/tf1" "$G/tf0" || true
