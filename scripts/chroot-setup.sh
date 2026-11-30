#!/usr/bin/env bash
set -euo pipefail

# Executed inside arch-chroot /mnt by scripts/install.py.
# Arguments:
#   $1: target username
#   $2: target hostname
#   $3: path to password file inside chroot (e.g. /root/.archforge-pass)
#   $4..: optional AUR packages to install via yay

if [[ $# -lt 3 ]]; then
  echo "Usage: $0 <username> <hostname> <password_file> [aur_packages...]" >&2
  exit 1
fi

USERNAME="$1"
HOSTNAME="$2"
PASS_FILE="$3"
shift 3
AUR_PACKAGES=("$@")

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TEMP_SUDOERS="/etc/sudoers.d/99-archforge-aur"

cleanup() {
  rm -f "$PASS_FILE" "$TEMP_SUDOERS"
}
trap cleanup EXIT

echo "[chroot] Configuring timezone, locale, and keymap..."
ln -sf /usr/share/zoneinfo/Asia/Tokyo /etc/localtime
hwclock --systohc

sed -i 's/^#\(en_US\.UTF-8 UTF-8\)/\1/' /etc/locale.gen
sed -i 's/^#\(ja_JP\.UTF-8 UTF-8\)/\1/' /etc/locale.gen
locale-gen

printf 'LANG=ja_JP.UTF-8\n' > /etc/locale.conf
printf 'KEYMAP=jp106\nXKBLAYOUT=jp\n' > /etc/vconsole.conf
printf '%s\n' "$HOSTNAME" > /etc/hostname

echo "[chroot] Configuring sudoers and Japanese input /etc skeleton..."
install -d -m 0750 /etc/sudoers.d
printf '%%wheel ALL=(ALL:ALL) ALL\n' > /etc/sudoers.d/10-wheel
chmod 0440 /etc/sudoers.d/10-wheel

if [[ -f "${SCRIPT_DIR}/etc/environment" ]]; then
  cat "${SCRIPT_DIR}/etc/environment" >> /etc/environment
fi

if [[ -f "${SCRIPT_DIR}/etc/skel/.config/fcitx5/profile" ]]; then
  install -d -m 0755 /etc/skel/.config/fcitx5
  install -m 0644 "${SCRIPT_DIR}/etc/skel/.config/fcitx5/profile" /etc/skel/.config/fcitx5/profile
fi

# Detect fcitx5 Wayland desktop entry for KDE Plasma 6 virtual keyboard.
FCITX_DESKTOP=""
for candidate in \
  /usr/share/applications/org.fcitx.Fcitx5.desktop \
  /usr/share/applications/fcitx5-wayland-launcher.desktop; do
  if [[ -f "$candidate" ]]; then
    FCITX_DESKTOP="$candidate"
    break
  fi
done

if [[ -n "$FCITX_DESKTOP" ]]; then
  install -d -m 0755 /etc/xdg /etc/skel/.config
  printf '[Wayland]\nInputMethod[$e]=%s\n' "$FCITX_DESKTOP" > /etc/xdg/kwinrc
  printf '[Wayland]\nInputMethod[$e]=%s\n' "$FCITX_DESKTOP" > /etc/skel/.config/kwinrc
fi

echo "[chroot] Creating user '${USERNAME}' with fish shell..."
if ! id "$USERNAME" >/dev/null 2>&1; then
  useradd -m -G wheel -s /usr/bin/fish "$USERNAME"
fi

if [[ ! -f "$PASS_FILE" ]]; then
  echo "Password file not found inside chroot." >&2
  exit 1
fi

{
  printf '%s:' "$USERNAME"
  cat "$PASS_FILE"
  printf '\nroot:'
  cat "$PASS_FILE"
  printf '\n'
} | chpasswd
rm -f "$PASS_FILE"

echo "[chroot] Installing systemd-boot..."
bootctl install --esp-path=/boot

echo "[chroot] Enabling NetworkManager, sddm, and ufw..."
systemctl enable NetworkManager.service sddm.service ufw.service
ufw default deny incoming
ufw default allow outgoing
ufw --force enable

echo "[chroot] Provisioning yay and AUR packages as '${USERNAME}'..."
printf '%s ALL=(ALL:ALL) NOPASSWD: ALL\n' "$USERNAME" > "$TEMP_SUDOERS"
chmod 0440 "$TEMP_SUDOERS"

runuser -u "$USERNAME" -- bash -euo pipefail -c '
  BUILD_DIR="$(mktemp -d)"
  trap "rm -rf \"$BUILD_DIR\"" EXIT
  git clone https://aur.archlinux.org/yay.git "$BUILD_DIR/yay"
  cd "$BUILD_DIR/yay"
  makepkg -si --noconfirm
'

if [[ ${#AUR_PACKAGES[@]} -gt 0 ]]; then
  runuser -u "$USERNAME" -- yay -S --noconfirm --needed "${AUR_PACKAGES[@]}"
fi

echo "[chroot] Provisioning complete."
