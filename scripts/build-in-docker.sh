#!/usr/bin/env bash
# Build the ISO inside archlinux containers (for Ubuntu hosts and CI).
# Output: ./out/archforge-*.iso (or $OUT_DIR)
#
#   HOST_WORK=/mnt/archforge-work   put the (large) work dir on the host
#                                   instead of inside the container
#   AUR_DIR=...                     where the built AUR repository is kept
#                                   (default: $HOST_WORK/aur-repo or ./work/aur-repo)
#   SKIP_AUR=1                      reuse the AUR repository from a previous run
#
# Two containers are used:
#   1. AUR build   - unprivileged; runs third-party PKGBUILDs (scripts/build-aur.sh)
#   2. ISO build   - --privileged (mkarchiso needs mounts); no AUR code runs here
set -euo pipefail

SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
IMAGE=${IMAGE:-archlinux:latest}
DOCKER=${DOCKER:-docker}
OUT_DIR=${OUT_DIR:-$SRC/out}
HOST_WORK=${HOST_WORK:-}
AUR_DIR=${AUR_DIR:-${HOST_WORK:-$SRC/work}/aur-repo}
SKIP_AUR=${SKIP_AUR:-0}

ids=(-e HOST_UID="$(id -u)" -e HOST_GID="$(id -g)")
keyring='pacman-key --init >/dev/null; pacman-key --populate archlinux >/dev/null'

# ------------------------------------------------------------ 1. AUR
if [[ $SKIP_AUR != 1 ]]; then
    rm -rf "$AUR_DIR"
    mkdir -p "$AUR_DIR"
    "$DOCKER" run --rm "${ids[@]}" \
        -v "$SRC":/src:ro -v "$AUR_DIR":/aur \
        "$IMAGE" bash -euo pipefail -c "
            $keyring
            /src/scripts/build-aur.sh /aur
            chown -R \"\$HOST_UID:\$HOST_GID\" /aur
        "
fi
[[ -f $AUR_DIR/archforge-aur.db ]] || { echo "error: no AUR repository in $AUR_DIR" >&2; exit 1; }

# ------------------------------------------------------------ 2. ISO
mkdir -p "$OUT_DIR"
mounts=(-v "$SRC":/src:ro -v "$OUT_DIR":/out -v "$AUR_DIR":/aur:ro)
work=/tmp/archforge-work
if [[ -n $HOST_WORK ]]; then
    mkdir -p "$HOST_WORK/build"
    mounts+=(-v "$HOST_WORK/build":/work)
    work=/work/iso
fi

"$DOCKER" run --rm --privileged "${mounts[@]}" "${ids[@]}" \
    -e WORK="$work" -e AUR_REPO=/aur \
    "$IMAGE" bash -euo pipefail -c "
        $keyring
        pacman -Syu --noconfirm --needed archiso
        OUT=/out /src/scripts/build-iso.sh
        rm -rf \"\$WORK\"
        chown -R \"\$HOST_UID:\$HOST_GID\" /out
    "
