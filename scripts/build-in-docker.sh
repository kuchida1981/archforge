#!/usr/bin/env bash
# Build the ISO inside an archlinux container (for Ubuntu hosts and CI).
# Output: ./out/archforge-*.iso (or $OUT_DIR)
#
#   HOST_WORK=/mnt/archforge-work   put the (large) work dir on the host
#                                   instead of inside the container
set -euo pipefail

SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
IMAGE=${IMAGE:-archlinux:latest}
DOCKER=${DOCKER:-docker}
OUT_DIR=${OUT_DIR:-$SRC/out}
HOST_WORK=${HOST_WORK:-}

mkdir -p "$OUT_DIR"
mounts=(-v "$SRC":/src:ro -v "$OUT_DIR":/out)
work=/tmp/archforge-work
if [[ -n $HOST_WORK ]]; then
    mkdir -p "$HOST_WORK"
    mounts+=(-v "$HOST_WORK":/work)
    work=/work/build
fi

# mkarchiso needs mount privileges -> --privileged.
"$DOCKER" run --rm --privileged "${mounts[@]}" \
    -e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)" -e WORK="$work" \
    "$IMAGE" bash -euo pipefail -c '
        pacman-key --init >/dev/null
        pacman-key --populate archlinux >/dev/null
        pacman -Syu --noconfirm --needed archiso
        OUT=/out /src/scripts/build-iso.sh
        rm -rf "$WORK"
        chown -R "$HOST_UID:$HOST_GID" /out
    '
