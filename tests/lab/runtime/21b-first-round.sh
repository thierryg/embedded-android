#!/system/bin/sh
# 21b-first-round.sh - device, root: first round of the loops of 21-java-bench without a profile, with one, and with the called methods
# dm.sh - first round of each loop in the installed package: without a profile, with one, with one that also names the callees
d=/data/local/tmp/jb; cd $d; PATH=$PATH:/apex/com.android.art/bin
cp profile.txt p1; cp p1 p2
for c in Square Stripe Triangle; do echo "HSPLorg/example/bench/Main\$$c;->area(I)I"; done >> p2
run() { a=$(pm path org.example.bench | sed 's/package://'); st=$(pm art dump org.example.bench | grep -o "status=[a-z-]*"); n=$(ls -l ${a%/*}/oat/x86_64/base.odex | tr -s " " | cut -d" " -f5); sleep 4; su shell sh -c "dalvikvm64 -Xusejit:true -cp $a org.example.bench.Main 15" | sed "s/^/$1 $st $n /"; }
one() { pm uninstall org.example.bench >/dev/null; case $1 in none) pm install javabench.apk >/dev/null;; *) cp $1 profile.txt; sh install-dm.sh $d >/dev/null 2>&1;; esac; run $1; }
for i in 1 2 3; do for o in none p1 p2 p2 p1 none; do one $o; done; done
pm uninstall org.example.bench
