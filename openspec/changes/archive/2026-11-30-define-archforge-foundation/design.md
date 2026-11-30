# Design: define-archforge-foundation

## Context

See [proposal.md](file:///home/kosuke/Documents/projects/archforge/openspec/changes/define-archforge-foundation/proposal.md) for motivation, target scope, and non-scope.
The project starts from an empty repository (plan + OpenSpec skeleton only). Development happens on the author's Arch Linux host, while installation testing will run in an iterative loop on QEMU on a separate machine.

## Goals / Non-Goals

**Goals:**
- Define a clean architectural split between base OS installation and custom post-install provisioning so Phase 2 can be tested quickly on QEMU using the official Arch ISO before building a custom `archiso` (Phase 3).
- Ensure every target requirement in `specs/` (`installation-profile`, `japanese-input-defaults`, `destructive-operation-safety`) has a clear implementation path without over-engineering early phases.

**Non-Goals:**
- Implementing the installer scripts, `archiso` profile, or interactive TUI in this change (those belong to subsequent implementation changes).
- Supporting encryption (LUKS), Btrfs, LVM, or hardware-specific dotfiles in the initial foundation.

## Decisions

### 1. Base installation via `archinstall` JSON + `arch-chroot` post-provisioning
- **Decision:** Generate `user_configuration.json` and `user_credentials.json` for `archinstall --config ... --creds ... --silent` to handle GPT/UEFI partitioning, `systemd-boot`, dual kernels (`linux` + `linux-lts`), official packages, and initial user creation. Follow immediately with an `archforge` post-install script running inside `arch-chroot` on the mounted target (`/mnt`).
- **Rationale:** Keeps disk formatting and bootloader setup reliable while isolating custom Archforge behavior (LTS default entry, `/etc` skeleton files, `ufw`, `yay`, `google-chrome`, opt-in AUR fonts) in versioned, readable scripts.
- **Alternatives considered:**
  - *Pure `pacstrap` + custom partitioning*: Full control, but unnecessary boilerplate and higher risk of subtle bootloader/fstab bugs early on.
  - *Importing `archinstall` Python internals*: Tightly coupled to `archinstall` internal APIs that change across Arch ISO releases.

### 2. Fast QEMU iteration loop before custom ISO builds
- **Decision:** Structure the Phase 2 installer so it can be fetched (e.g., via `git clone`) and executed directly inside an official Arch Linux Live ISO running on QEMU on the test machine, deferring `archiso` packaging to Phase 3.
- **Rationale:** Rebuilding an ISO on every script tweak slows down debugging. Separating the installer logic from `archiso` lets the QEMU test loop run in minutes.

### 3. System-wide Japanese input via `/etc/skel`, `/etc/xdg`, and `/etc/environment`
- **Decision:** Place `fcitx5` + `mozc` defaults under `/etc` during `arch-chroot` provisioning:
  - `/etc/skel/.config/fcitx5/profile` (pre-configuring `mozc` as an active input method)
  - `/etc/xdg/kwinrc` or `/etc/skel/.config/kwinrc` (enabling `fcitx5` as the Wayland virtual keyboard in KDE Plasma)
  - `/etc/environment` (environment variables needed for XWayland / Electron apps such as Chrome)
- **Rationale:** Ensures both the initially created user and any future users receive working Japanese input immediately without manual GUI setup. Exact Plasma 6 Wayland keys will be verified directly in the QEMU loop.

### 4. Non-root AUR provisioning inside `arch-chroot`
- **Decision:** Install `base-devel` and `git` via official packages, then run `arch-chroot` tasks as the created non-root user to build `yay` from AUR and install `google-chrome` (plus any opted-in AUR Japanese fonts). Use a temporary restricted `sudoers` drop-in during provisioning and remove it before finishing, leaving standard `wheel` sudoers active.
- **Rationale:** `makepkg` and `yay` refuse to run as `root`. Temporarily allowing unattended `pacman` invocation only during the chroot phase avoids mid-install password prompts while keeping the final system secure.

### 5. Ephemeral credentials and log redaction
- **Decision:** Keep generated `user_credentials.json` in a temporary directory with `0600` permissions, delete it on exit (including error traps), and never echo passwords or credential payloads to stdout/stderr or log files.
- **Rationale:** Meets the `destructive-operation-safety` specification even when logs are saved for debugging failed QEMU runs.

## Risks / Trade-offs

- **Network dependency during AUR build in chroot** -> Installation requires working internet access and functioning Arch/AUR mirrors; Phase 2 testing on QEMU will verify error reporting if `yay` or AUR downloads fail.
- **AUR font build time** -> Opting into dozens of AUR font packages increases install duration; making AUR fonts opt-in keeps the default loop fast.
- **Plasma 6 Wayland IM behavior changes** -> `/etc/xdg/kwinrc` vs `/etc/skel/.config/kwinrc` precedence may need adjustment once observed in the live QEMU KDE session.
