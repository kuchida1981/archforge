# Tasks

## 1. System Configuration Templates (`configs/etc/`)

- [x] 1.1 Create `/etc` Japanese input templates (`configs/etc/environment`, `configs/etc/skel/.config/fcitx5/profile`) and verify formatting
- [x] 1.2 Create `scripts/packages.py` (or package manifest helper) defining official base/KDE/font packages and opt-in AUR font packages matching `docs/system-inventory/`

## 2. Bootstrap Installer & Chroot Provisioning (`scripts/`)

- [x] 2.1 Implement `scripts/install.py` with UEFI pre-flight checks, `lsblk -J` disk listing (path, size, model), interactive prompts (`getpass` password confirmation), final destructive confirmation, `--dry-run`, `sgdisk`/`mkfs`/`pacstrap`/`genfstab`, `systemd-boot` LTS-default config generation, and secret-safe logging
- [x] 2.2 Implement `scripts/chroot-setup.sh` for locale/keymap, `wheel` sudoers, user creation (`fish` shell), `/etc` skeleton deployment, `sddm`/`NetworkManager`/`ufw` service enablement, and non-root `yay` + `google-chrome` (+ opt-in AUR fonts) provisioning with `EXIT` trap cleanup

## 3. Local Automated Verification (`tests/`)

- [x] 3.1 Add `tests/test_install.py` (`unittest`) verifying disk parsing, package list assembly (with and without AUR font opt-in), `systemd-boot` loader/entry generation, secret redaction in logs, and `--dry-run` safety, and run `python3 -m unittest discover -s tests`
- [x] 3.2 Run `bash -n scripts/chroot-setup.sh`, `python3 -m py_compile scripts/install.py scripts/packages.py`, and `openspec validate "bootstrap-arch-installation" --strict`

## Workflow follow-up

- Open Draft PR for `feat/bootstrap-arch-installation` with local automated checks passing.
- Execute QEMU verification checklist on the test machine booting the official Arch Linux Live ISO before merging.
