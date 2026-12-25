#!/bin/bash
# test.sh - install a base and a split, add another one, then try three installations to refuse.
cd "$(dirname "$0")" && . ../lib.sh
need_device
package=org.example.splits
for f in bin/split/*.apk session.sh; do
    push "$f"
done
# hello LANGUAGE: the string that the application finds
hello() { sh_user "content call --uri content://$package --method $1"; }
expect "base and French in one session" "^Success$" "$(sh_user "sh $T/session.sh $T/base.apk $T/fr.apk")"
expect "French comes from the split" "hello=Bonjour" "$(hello fr)"
expect "German is not there" "hello=Good morning" "$(hello de)"
expect "add German later" "^Success$" "$(sh_user "sh $T/session.sh -p $package $T/de.apk")"
expect "German now" "splits=\[config.de, config.fr\].*Guten Morgen" "$(hello de)"
sh_user "pm path $package"
expect "a split alone is refused" "Full install must include a base" "$(sh_user "pm install -r -t $T/fr.apk")"
expect "an older version is refused" "VERSION_DOWNGRADE" "$(sh_user "pm install -r -t $T/old.apk")"
expect "another key is refused" "UPDATE_INCOMPATIBLE" "$(sh_user "pm install -r -t $T/other.apk")"
sh_user "pm uninstall $package" >/dev/null
sh_user "cd $T && rm -f base.apk fr.apk de.apk old.apk other.apk session.sh"
finish
