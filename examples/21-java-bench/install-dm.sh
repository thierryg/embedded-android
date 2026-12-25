#!/system/bin/sh
# install-dm.sh DIRECTORY - runs on the device, as root: install javabench.apk with a baseline
# profile, as an application store does. Root is for profman only: SELinux lets artd and
# installd execute it, and not the user "shell". On a computer, Android Studio includes one.
#
# profile.txt names the methods and the classes to compile: H = hot, S = used at the start,
# P = used after the start. profman turns it into the binary format; a .dm file is a zip file
# that contains it and that has the name of the APK.
cd "$1" || exit 1
PATH=$PATH:/apex/com.android.art/bin

# [snippet:profile]
profman --create-profile-from=profile.txt --apk=javabench.apk --dex-location=base.apk \
    --reference-profile-file=primary.prof --output-profile-type=app
profman --dump-only --profile-file=primary.prof
# [/snippet]
# There is no zip command in Android: Java makes the archive (see ZipDm in Main.java).
CLASSPATH=javabench.apk app_process / org.example.bench.ZipDm primary.prof base.dm

# [snippet:session]
session=$(pm install-create | grep -o '[0-9]*')
for part in javabench.apk:base.apk base.dm:base.dm; do
    file=${part%:*}
    pm install-write -S "$(stat -c %s "$file")" "$session" "${part#*:}" "$file"
done
pm install-commit "$session"
# [/snippet]
