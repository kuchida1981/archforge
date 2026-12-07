#!/usr/bin/env bash
# Build the archforge ISO. Must run as root on Arch Linux with archiso installed
# (on other hosts use scripts/build-in-docker.sh).
#
#   WORK=/path/to/workdir OUT=/path/to/outdir ./scripts/build-iso.sh
#
# If aur/*.txt lists packages, AUR_REPO must point to the repository built by
# scripts/build-aur.sh (build-in-docker.sh does both).
set -euo pipefail

SRC=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
WORK=${WORK:-$SRC/work}
OUT=${OUT:-$SRC/out}
PROFILE=$WORK/profile
AF=$PROFILE/airootfs/opt/archforge

log() { printf '\n==> %s\n' "$*"; }
die() { printf 'error: %s\n' "$*" >&2; exit 1; }

read_list() { sed -e 's/#.*//' "$@" | tr -s ' \t' '\n' | sed '/^$/d'; }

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
install -Dm644 "$SRC/installer/pacman.conf" "$AF/pacman.conf"
install -Dm644 -t "$AF/packages" "$SRC"/packages/*.txt
install -Dm644 -t "$AF/aur" "$SRC"/aur/*.txt
install -Dm644 -t "$AF/services" "$SRC"/services/*.txt
install -Dm644 -t "$AF/selftest" "$SRC"/installer/selftest/*

log "Building offline repository"
shopt -s nullglob
aur_lists=("$SRC"/aur/*.txt)
mapfile -t pkgs < <(read_list "$SRC"/packages/*.txt "${aur_lists[@]}")
dbpath=$WORK/repo-db
mkdir -p "$dbpath" "$AF/repo"

# 依存解決用の pacman.conf: 公式 (multilib 含む) + ビルド済み AUR リポジトリ
conf=$WORK/pacman-build.conf
cp /etc/pacman.conf "$conf"
sed -i '/^#\[multilib\]/,/^#Include/ s/^#//' "$conf"
if ((${#aur_lists[@]})) && [[ -n $(read_list "${aur_lists[@]}") ]]; then
    [[ -f ${AUR_REPO:-}/archforge-aur.db ]] \
        || die "aur/*.txt lists packages but AUR_REPO (output of scripts/build-aur.sh) is not set"
    cat >> "$conf" <<EOF

[archforge-aur]
SigLevel = Optional TrustAll
Server = file://$AUR_REPO
EOF
fi
pm=(pacman --config "$conf" --dbpath "$dbpath")

"${pm[@]}" -Sy
# 空の DB に対して依存解決 = 新規インストール時に入る全パッケージ。
# provider の選択をここで確定させ、インストーラーはこの一覧をそのまま入れる。
mapfile -t resolved < <("${pm[@]}" -Sp --print-format '%n' --noconfirm "${pkgs[@]}" \
                        | grep -E '^[a-z0-9@._+-]+$')
((${#resolved[@]})) || die "dependency resolution returned nothing"
printf '%s\n' "${resolved[@]}" > "$AF/resolved.txt"
# グループを展開した「明示インストール」扱いのパッケージ一覧
for p in "${pkgs[@]}"; do
    members=$("${pm[@]}" -Sgq "$p" 2>/dev/null || true)
    if [[ -n $members ]]; then printf '%s\n' "$members"; else printf '%s\n' "$p"; fi
done | sort -u > "$AF/explicit.txt"
# AUR パッケージも file:// から --cachedir へコピーされる
"${pm[@]}" -Sw --noconfirm --cachedir "$AF/repo" "${resolved[@]}"
repo_pkgs=("$AF"/repo/*.pkg.tar.zst "$AF"/repo/*.pkg.tar.xz)
repo-add -q "$AF/repo/archforge.db.tar.gz" "${repo_pkgs[@]}"
printf '  -> %d packages, %s\n' "${#repo_pkgs[@]}" "$(du -sh "$AF/repo" | cut -f1)"

log "Running mkarchiso"
mkarchiso -v -w "$WORK/mkarchiso" -o "$OUT" "$PROFILE"

log "Done"
ls -lh "$OUT"
