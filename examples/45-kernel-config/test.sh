#!/bin/bash
# test.sh - check a configuration written for the test, then the one of the running kernel.
cd "$(dirname "$0")" && . ../lib.sh
configs=bin/configs

# both ARGS...: run the Python version, and check that the bash version prints the same text
both() {
    out=$(./kconfig_check.py "$@") && status=0 || status=$?
    diff <(echo "$out") <(./kconfig_check.sh "$@") >/dev/null || ko "kconfig_check.sh differs for $*"
}
printf 'CONFIG_A=y\nCONFIG_B=m\n# CONFIG_C is not set\nCONFIG_ARM64=y\n' > bin/own.config
printf '# comment\nCONFIG_A=y\nCONFIG_B=y\n# CONFIG_C is not set\n# CONFIG_D is not set\nCONFIG_E=y\n' > bin/base.config
printf '<kernel minlts="1.2.3" />\n%s' "$(for arch in ARM64 X86_64; do
    printf '<group>\n<conditions>\n<config>\n<key>CONFIG_%s</key>\n<value type="bool">y</value>\n</config>\n</conditions>\n' $arch
    printf '<config>\n<key>CONFIG_ONLY_%s</key>\n<value type="bool">y</value>\n</config>\n</group>\n' $arch; done)" > bin/cond.xml
both bin/own.config bin/base.config bin/cond.xml
expect "a module does not satisfy =y" "CONFIG_B: required y, found m" "$out"
expect "an unknown option is reported" "CONFIG_E: required y, found .unknown" "$out"
expect "the group of the architecture applies, not the other" "ONLY_ARM64" "$(grep -v ONLY_X86 <<<"$out")"
expect "six requirements, three problems" "^6 requirements, 3 not satisfied" "$out"
expect "the exit status says so" 1 $status

need_device
adb exec-out cat /proc/config.gz </dev/null > bin/config.gz
for dir in t/android-5.10 b/android-6.12 c/android-6.18; do
    both bin/config.gz $configs/$dir/android-base.config $configs/$dir/android-base-conditional.xml
    echo "== $dir"; echo "$out"
done
expect "the running kernel satisfies its own release" ", 0 not satisfied" "$out"
finish
