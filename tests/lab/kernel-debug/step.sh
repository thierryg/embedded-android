#!/bin/bash
# step.sh - build an out-of-tree kernel module step by step and print its modinfo
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/h/t1
N=$(realpath ../../tools/ndk/toolchains/llvm/prebuilt/linux-x86_64/bin)
grep -n "protected" Makefile scripts/Makefile.modpost scripts/Makefile.modfinal | head
: > protected_module_names_list
cp -r ../common/kernel/*.h kernel/ ; cp -r ../common/kernel/locking ../common/kernel/time kernel/ 2>/dev/null
bash ../k.sh -j4 -f scripts/Makefile.build obj=scripts scripts/module.lds 2>&1 | tail -3
[ -f scripts/module.lds ] || $N/clang -E -P -Uunix -x assembler-with-cpp -nostdinc -I./arch/x86/include -I./arch/x86/include/generated -I./include -I./arch/x86/include/uapi -I./arch/x86/include/generated/uapi -I./include/uapi -I./include/generated/uapi -include ./include/linux/compiler-version.h -include ./include/linux/kconfig.h -D__KERNEL__ scripts/module.lds.S -o scripts/module.lds
bash ../k.sh M=$PWD/../m1 modules 2>&1 | grep -v "Android (" | tail -20
modinfo ../m1/m1.ko
