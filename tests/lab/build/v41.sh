#!/bin/bash
# v41.sh - convert compiled Java classes to DEX with D8 in release mode for API 37
cd $1; java -cp $2/r8.jar com.android.tools.r8.D8 --release --min-api 37 --lib $2/sdk/public/android.jar --output o41 $(find classes -name '*.class')
