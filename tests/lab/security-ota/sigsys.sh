#!/bin/bash
# sigsys.sh - who handles SIGSYS in an application
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
grep -rn 'SIGSYS' art/runtime art/sigchainlib system/core/debuggerd/handler system/core/debuggerd/include system/core/debuggerd/debuggerd_handler.cpp bionic/libc/bionic frameworks/base/core/jni 2>/dev/null | grep -v _test | head -30
grep -n 'signal\b\|sigaction(' art/sigchainlib/sigchain.cc | head -40
