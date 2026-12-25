#!/bin/bash
# as.sh: the apksigner of the build
. "$(dirname "${BASH_SOURCE[0]}")/../lab.sh"
exec java -Djava.library.path=$LAB/w/K -jar $LAB/w/K/apksigner.jar "$@"
