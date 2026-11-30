# Design: bootstrap-arch-installation

## Context

See [proposal.md](file:///home/kosuke/Documents/projects/archforge/openspec/changes/bootstrap-arch-installation/proposal.md) and the promoted specs under [openspec/specs/](file:///home/kosuke/Documents/projects/archforge/openspec/specs/installation-profile/spec.md).
The target test loop runs on QEMU on a separate machine booting from the official Arch Linux Live ISO.

## Goals / Non-Goals

**Goals:**
- Provide a self-contained, transparent installer under `scripts/` that can be cloned and run directly from the official Arch Linux Live ISO.
- Support `--dry-run` and deterministic local unit tests (`tests/`) so core logic (disk listing, `systemd-boot` config generation, secret redaction, package list assembly) is verified before running on QEMU.

**Non-Goals:**
- Custom `archiso` ISO packaging (Phase 3).
- Full TUI widgets (Phase 4); simple, clear CLI prompts suffice here.

## Decisions

### 1. Direct `sgdisk` + `pacstrap` + `bootctl` instead of `archinstall --config` JSON
- **Decision:** Implement partitioning (`sgdisk`), formatting (`mkfs.fat`, `mkfs.ext4`), base installation (`pacstrap`), `fstab` generation (`genfstab`), and `arch-chroot` provisioning directly in clean Python/Bash scripts rather than generating `archinstall` JSON files.
- **Rationale:** `archinstall` JSON schemas (especially `disk_config`) vary across Arch ISO releases and fail with opaque validation errors if fields shift. Standard Arch commands (`sgdisk`, `pacstrap`, `genfstab`, `bootctl`) have stable interfaces, produce transparent logs during QEMU debugging, and give full control over destructive confirmations and secret handling.
- **Note on earlier foundation design:** `define-archforge-foundation/design.md` initially proposed `archinstall --config` JSON; this change supersedes that implementation detail while keeping all promoted spec requirements intact.

### 2. Python orchestrator (`scripts/install.py`) + `arch-chroot` shell script (`scripts/chroot-setup.sh`)
- **Decision:** Use Python 3 (standard library only, guaranteed present on the official Arch ISO) for disk discovery (`lsblk -J`), user prompts (`getpass`), final confirmation, `--dry-run`, secret-safe logging, and orchestrating `sgdisk`/`mkfs`/`pacstrap`/`arch-chroot`, paired with a focused `scripts/chroot-setup.sh` executed inside `/mnt`.
- **Rationale:** Python standard library avoids external dependency issues on the Live ISO, makes JSON parsing (`lsblk -J`) clean, and enables `unittest` coverage on the development host without `archinstall` installed.

### 3. Secret handling via temporary file with `0600` permissions and `trap` cleanup
- **Decision:** Pass the user password into `arch-chroot` via a temporary file inside `/mnt/root/.archforge-pass` (`0600`) that is immediately read by `chpasswd` and shredded/removed via an `EXIT` trap, never passed on command-line arguments (`ps` visible) or printed to logs.
- **Rationale:** Prevents password exposure in process listings, terminal output, and installation logs.

### 4. Japanese input defaults in `configs/etc/`
- **Decision:** Store static configuration templates under `configs/etc/`:
  - `configs/etc/environment`: `XMODIFIERS=@im=fcitx` (and `SDL_IM_MODULE=fcitx`) for XWayland/Electron compatibility.
  - `configs/etc/skel/.config/fcitx5/profile`: Pre-configured `fcitx5` profile enabling `keyboard-jp` and `mozc`.
  - `configs/etc/xdg/kwinrc`: Wayland virtual keyboard entry pointing to `org.fcitx.Fcitx5.desktop` for KDE Plasma 6.
- **Rationale:** Copied directly into `/mnt/etc/` during provisioning so the initial user and any subsequent users automatically inherit working Japanese input.

### 5. `systemd-boot` LTS default configuration
- **Decision:** Generate `/boot/loader/loader.conf` with `default arch-lts.conf` and `/boot/loader/entries/arch-lts.conf` + `/boot/loader/entries/arch.conf` referencing the root partition `PARTUUID` discovered via `blkid`.
- **Rationale:** Guarantees `linux-lts` is the default boot target while keeping `linux` available in the boot menu.

## Risks / Trade-offs

- **Plasma 6 Wayland IM key name (`kwinrc`)** -> Exact desktop file path (`/usr/share/applications/org.fcitx.Fcitx5.desktop` vs `fcitx5-wayland-launcher.desktop`) may depend on the `fcitx5` package version; `chroot-setup.sh` will auto-detect which `.desktop` file exists in `/usr/share/applications/` before writing `kwinrc`.
- **AUR build failures in chroot** -> Temporary NOPASSWD `sudoers` drop-in (`/etc/sudoers.d/99-archforge-aur`) is cleaned up via an `EXIT` trap even if `yay` or `google-chrome` build fails.
