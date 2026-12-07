#!/usr/bin/env bash
# Build the ISO inside an archlinux container (for Ubuntu hosts and CI).
# Output: ./out/archforge-*.iso
set -euo pipefail

SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
IMAGE=${IMAGE:-archlinux:latest}
DOCKER=${DOCKER:-docker}

mkdir -p "$SRC/out"

# mkarchiso needs mount privileges -> --privileged.
# The work dir stays inside the container; only out/ is written to the host.
"$DOCKER" run --rm --privileged \
    -v "$SRC":/src:ro \
    -v "$SRC/out":/out \
    -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" \
    "$IMAGE" bash -euo pipefail -c '
        pacman-key --init >/dev/null
        pacman-key --populate archlinux >/dev/null
        pacman -Syu --noconfirm --needed archiso
        WORK=/tmp/archforge-work OUT=/out /src/scripts/build-iso.sh
        chown -R "$HOST_UID:$HOST_GID" /out
    '
