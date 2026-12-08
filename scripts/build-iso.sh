#!/usr/bin/env bash
# Build the archforge ISO. Must run as root on Arch Linux with archiso installed
# (on other hosts use scripts/build-in-docker.sh).
#
#   WORK=/path/to/workdir OUT=/path/to/outdir ./scripts/build-iso.sh
#
# The ISO only carries the installer and the package/service lists; packages
# are downloaded from the mirrors and the AUR at install time.
set -euo pipefail

SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${WORK:-$SRC/work}
OUT=${OUT:-$SRC/out}
PROFILE=$WORK/profile
AF=$PROFILE/airootfs/opt/archforge

log() { printf '\n==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

[[ $EUID == 0 ]] || die "must be run as root"
command -v mkarchiso >/dev/null || die "archiso is not installed"

log "Preparing profile from releng"
rm -rf "$WORK"
mkdir -p "$WORK" "$OUT"
cp -a /usr/share/archiso/configs/releng "$PROFILE"

sed -i \
    -e 's/^iso_name=.*/iso_name="archforge"/' \
    -e '/^iso_label=/s/"ARCH_/"ARCHFORGE_/' \
    -e 's/^iso_publisher=.*/iso_publisher="archforge"/' \
    -e 's/^iso_application=.*/iso_application="archforge installer"/' \
    "$PROFILE/profiledef.sh"
cat >> "$PROFILE/profiledef.sh" <<'EOF'
file_permissions+=(["/usr/local/bin/archforge-install"]="0:0:755")
EOF

log "Adding installer"
install -Dm755 "$SRC/installer/archforge-install" "$PROFILE/airootfs/usr/local/bin/archforge-install"
install -Dm644 "$SRC/installer/archforge-autoinstall.service" \
    "$PROFILE/airootfs/etc/systemd/system/archforge-autoinstall.service"
mkdir -p "$PROFILE/airootfs/etc/systemd/system/multi-user.target.wants"
ln -sf ../archforge-autoinstall.service \
    "$PROFILE/airootfs/etc/systemd/system/multi-user.target.wants/archforge-autoinstall.service"

install -Dm644 "$SRC/config/archforge.conf" "$AF/archforge.conf"
install -Dm644 -t "$AF/packages" "$SRC"/packages/*.txt
install -Dm644 -t "$AF/aur" "$SRC"/aur/*.txt
install -Dm644 -t "$AF/services" "$SRC"/services/*.txt
install -Dm644 -t "$AF/selftest" "$SRC"/installer/selftest/*

log "Running mkarchiso"
mkarchiso -v -w "$WORK/mkarchiso" -o "$OUT" "$PROFILE"

log "Done"
ls -lh "$OUT"
