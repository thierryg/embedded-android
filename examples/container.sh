#!/bin/bash
# container.sh - run a command in the container of the examples, in the current directory.
#
# Usage: container.sh COMMAND [ARGS...]      for example: container.sh javac -version
#
# The container (Dockerfile) sees only $AA_WORK, and the examples if they are on a local disk
# (Docker cannot read a directory mounted by a user, with sshfs for example). It runs as the
# current user, without network. With AA_NATIVE=1 the command runs directly on this machine.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
. "$here/env.sh"
[ "${AA_NATIVE:-0}" = 1 ] && exec "$@"
docker image inspect "$AA_IMAGE" >/dev/null 2>&1 || docker build -t "$AA_IMAGE" - < "$here/Dockerfile"
mkdir -p "$AA_WORK"
mounts=(-v "$AA_WORK:$AA_WORK")
case $(stat -f -c %T "$here") in fuse*) ;; *) mounts+=(-v "$here:$here") ;; esac
exec docker run --rm --network none -u "$(id -u):$(id -g)" -e HOME=/tmp "${mounts[@]}" -w "$PWD" "$AA_IMAGE" "$@"
