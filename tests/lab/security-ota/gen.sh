#!/bin/bash
# gen.sh - generation of a package: ota_from_target_files and delta_generator
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
cd $LAB/w/aosp
R=build/make/tools/releasetools
sed -n '/^def GenerateAbOtaPackage/,/^def /p' $R/ota_from_target_files.py | head -330
