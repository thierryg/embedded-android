# lab.sh - directories used by the scripts of tests/lab. They source this file.
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)   # this repository
LAB=${LAB:-$HOME/android-lab}                           # sources, images, and results: outside of the repository
AA_WORK=${AA_WORK:-$LAB/w}                              # work directory of the examples (examples/env.sh)
export REPO LAB AA_WORK
