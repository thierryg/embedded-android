#!/bin/bash
# cmpstub.sh - compare the outputs of ndkstubgen and two reimplementations on every map.txt file of AOSP
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB; B=$S/tmpI/stub; mkdir -p $B
cp $REPO/examples/10c-ndkstub/mapstub.* $B/
echo '{"O":26,"Q":29,"R":30,"S":31,"T":33,"UpsideDownCake":34,"VanillaIceCream":35,"Baklava":36,"CinnamonBun":37,"Tiramisu":33,"S-V2":32,"G":9}' > $B/api.json
export PYTHONDONTWRITEBYTECODE=1
G=$S/w/aosp/build/soong/cc
n=0; bad=0
for m in $(find $S/w/aosp -name '*.map.txt' -not -path '*/tests/*'); do for o in "--api 29 --arch arm64" "--api current --arch x86_64 --llndk" "--api 35 --arch arm --systemapi" "--api 30 --arch riscv64 --apex" "--api 37 --arch x86 --llndk --no-ndk"; do
 n=$((n+1))
 PYTHONPATH=$G/symbolfile/..:$G/symbolfile:$G python3 $G/ndkstubgen/__init__.py $o --api-map $B/api.json $m $B/r.c $B/r.map $B/r.list > $B/r.out 2>&1; r=$?
 python3 $B/mapstub.py $o $m $B/a > $B/a.out 2>&1; a=$?; bash $B/mapstub.sh $o $m $B/b > $B/b.out 2>&1; b=$?
 if [ $r != 0 ] || [ $a != 0 ]; then echo "$r $a $b $(basename $m) $o: $(tail -1 $B/r.out | cut -c1-150) | $(tail -1 $B/a.out| cut -c1-150) | $(tail -1 $B/b.out| cut -c1-150)"; cmp -s $B/a.out $B/b.out || echo "MSG DIFF"; continue; fi
 cmp -s $B/r.c $B/a.c && cmp -s $B/r.map $B/a.map && cmp -s $B/r.list $B/a.list && cmp -s $B/a.c $B/b.c && cmp -s $B/a.map $B/b.map && cmp -s $B/a.list $B/b.list && cmp -s $B/a.out $B/b.out || { bad=$((bad+1)); echo "DIFF $m $o"; }
done; done; echo "$n runs, $bad different"
