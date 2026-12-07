#!/usr/bin/env bash
# Build the AUR packages listed in aur/*.txt into a local pacman repository.
#
#   scripts/build-aur.sh OUTDIR
#
# Must run as root inside a DISPOSABLE Arch Linux container: it creates a build
# user with passwordless sudo, installs yay and every build dependency, and
# executes third-party PKGBUILDs. Do not run it on a real system.
# scripts/build-in-docker.sh runs it in a separate, unprivileged container.
set -euo pipefail

OUTDIR=${1:?usage: $0 OUTDIR}
SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BUILDER=builder

log() { printf '\n==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }
read_list() { sed -e 's/#.*//' "$@" | tr -s ' \t' '\n' | sed '/^$/d'; }

[[ $EUID == 0 ]] || die "must be run as root (in a container)"
[[ -f /.dockerenv || -n ${container:-} ]] || die "refusing to run outside a container"

mapfile -t pkgs < <(read_list "$SRC"/aur/*.txt)
((${#pkgs[@]})) || { echo "no AUR packages listed"; exit 0; }

log "Preparing build environment"
sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' /etc/pacman.conf
pacman -Syu --noconfirm --needed base-devel git sudo
id "$BUILDER" &>/dev/null || useradd -m "$BUILDER"
echo "$BUILDER ALL=(ALL) NOPASSWD: ALL" > /etc/sudoers.d/90-builder
chmod 440 /etc/sudoers.d/90-builder

mkdir -p "$OUTDIR"
chown "$BUILDER:" "$OUTDIR"

# Packages go straight to OUTDIR; skip -debug split packages.
install -d -o "$BUILDER" "/home/$BUILDER/.config/pacman"
cat > "/home/$BUILDER/.config/pacman/makepkg.conf" <<EOF
PKGDEST=$OUTDIR
OPTIONS+=(!debug)
MAKEFLAGS="-j$(nproc)"
EOF
chown -R "$BUILDER:" "/home/$BUILDER/.config"

as_builder() { runuser -u "$BUILDER" -- env HOME="/home/$BUILDER" "$@"; }

log "Bootstrapping yay"
as_builder bash -euo pipefail -c '
    cd ~
    rm -rf yay-bootstrap
    git clone --depth 1 https://aur.archlinux.org/yay.git yay-bootstrap
    cd yay-bootstrap
    makepkg -si --noconfirm
'

log "Building ${#pkgs[@]} AUR packages"
as_builder yay -S --noconfirm \
    --answerclean None --answerdiff None --answeredit None \
    --removemake --cleanafter \
    "${pkgs[@]}"

log "Creating repository"
cd "$OUTDIR"
rm -f ./*-debug-*.pkg.tar.*
shopt -s nullglob
built=(./*.pkg.tar.zst ./*.pkg.tar.xz)
((${#built[@]})) || die "no packages were built"
rm -f archforge-aur.db* archforge-aur.files*
repo-add -q archforge-aur.db.tar.gz "${built[@]}"
printf '  -> %d packages, %s\n' "${#built[@]}" "$(du -sh . | cut -f1)"
