#!/bin/bash
# n.sh - list directories of AOSP prebuilts (SDK, NDK, tools) through the Gitiles JSON interface
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
S=$LAB
R=a4fe57362cba2d33571a7ade0d96d84ba6d5f6b7
g() { curl -s "https://android.googlesource.com/platform/$1/+/$2/?format=JSON" | tail -n +2 | python3 -c 'import json,sys; print(" ".join(e["name"]+("/" if e["type"]=="tree" else "") for e in json.load(sys.stdin)["entries"]))'; }
g prebuilts/sdk $R; echo; g prebuilts/sdk $R/37.2; echo; g prebuilts/sdk $R/tools; echo; g prebuilts/sdk $R/tools/linux/bin; echo; g prebuilts/sdk $R/extensions; echo; g prebuilts/sdk $R/extensions/24; echo; g prebuilts/module_sdk/Wifi be7d2d0e3a9dc2c1cf89e3a044e050d7428132a3; echo;  g prebuilts/module_sdk/Wifi be7d2d0e3a9dc2c1cf89e3a044e050d7428132a3/current; echo; g prebuilts/ndk a43fadc73493b1a02ceda8ea47bd42ccd6ac6944; echo; g prebuilts/ndk a43fadc73493b1a02ceda8ea47bd42ccd6ac6944/current;echo; g prebuilts/ndk a43fadc73493b1a02ceda8ea47bd42ccd6ac6944/current/sources; echo; g prebuilts/build-tools e140418eb4753f83275e36ab4490d4724dea3e0e/linux-x86/bin; echo; g prebuilts/cmdline-tools 0983f3bdb2a508af925164ca1f5cb007f8e66032;  echo; g prebuilts/cmdline-tools 0983f3bdb2a508af925164ca1f5cb007f8e66032/tools/bin; echo; g prebuilts/devtools 4bfccde5c7e9ea06f821db40ef0af54f6695c320; echo; g prebuilts/tools 2d3e96a59ba80ab56d99e83ac98998e20a6e92ed;
