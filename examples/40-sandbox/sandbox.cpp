// sandbox.cpp - the probe as a native program: adb shell /data/local/tmp/sandbox [DIRECTORY]
#include <stdio.h>

#include "jni/probe.h"

// Print the report; DIRECTORY (default: /data/local/tmp) receives a small temporary file.
int main(int argc, char **argv) {
    fputs(probe(argc > 1 ? argv[1] : "/data/local/tmp").c_str(), stdout);
    return 0;
}
