# report.sh - functions shared by test.sh and test-system.sh. The result is in the variable out.
#
#   title TEXT         print the name of a part
#   install WAY        install bin/app-WAY.apk          install_file FILE   install bin/FILE
#   install_library N  install the library as a package, version N
#   report WAY METHOD [ARG]   ask the application for its report, and print it
APP=org.example.greeting.app
title() { echo; echo "== $1"; }
install_file() {
    push "bin/$1"
    out=$(sh_user "pm install -r $T/$1")
    echo "install $1: $(cut -c1-90 <<<"$out")"
}
install() { install_file "app-$1.apk"; }
install_library() { install_file "greeting-library-$1.apk"; }
report() {
    out=$(sh_user "content call --uri content://$APP.$1 --method $2 ${3:+--arg $3}" |
        sed -e '1d' -e '/^}\]$/d' -e 's/~~[^/]*/~~.../' -e 's/-[A-Za-z0-9_-]*==/-.../')
    sed 's/^/    /' <<<"$out"
}
