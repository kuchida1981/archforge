# installation-profile Specification

## Purpose

Defines the target Arch Linux system profile that `archforge` reproduces, covering boot configuration, desktop environment, user privileges, Japanese fonts, and AUR package provisioning.

## Requirements

### Requirement: Dual-kernel UEFI boot with LTS default
The installer SHALL configure the target system for UEFI/GPT booting with `systemd-boot`, install both `linux` and `linux-lts` kernels, and set `linux-lts` as the default boot entry.

#### Scenario: System boots into LTS kernel by default
- **WHEN** the target system completes installation and reboots without manual boot menu selection
- **THEN** `systemd-boot` selects the `linux-lts` entry by default while keeping the standard `linux` entry selectable

### Requirement: KDE Plasma desktop and essential network/firewall services
The installer SHALL install KDE Plasma with `sddm`, `konsole`, `dolphin`, `NetworkManager`, and `ufw`, and SHALL enable `sddm`, `NetworkManager`, and `ufw` for automatic startup on boot.

#### Scenario: Graphical login and firewall are active after reboot
- **WHEN** the installed system boots for the first time
- **THEN** the graphical login manager (`sddm`) starts with KDE Plasma available, `NetworkManager` manages networking, and `ufw` is enabled

### Requirement: Default non-root user with sudo and fish shell
The installer SHALL create a non-root user account with the specified username, add that user to the `wheel` group with `sudo` execution permitted, and set `/usr/bin/fish` as the user's default login shell.

#### Scenario: Created user logs in with fish and runs sudo
- **WHEN** the created user logs in to a terminal or desktop session
- **THEN** the default login shell is `fish` and the user can execute administrative commands via `sudo`

### Requirement: Default official Japanese fonts and opt-in AUR fonts
The installer SHALL install official repository Japanese font packages by default and SHALL allow optional installation of curated AUR Japanese font packages via opt-in selection.

#### Scenario: Default installation includes official Japanese fonts only
- **WHEN** the user proceeds without opting in to extra AUR fonts
- **THEN** official repository Japanese fonts are installed and AUR Japanese fonts are skipped

#### Scenario: Opt-in installation includes extra AUR Japanese fonts
- **WHEN** the user opts in to extra AUR Japanese fonts before installation begins
- **THEN** both official Japanese fonts and the selected AUR Japanese fonts are installed on the target system

### Requirement: Provision yay and Google Chrome inside arch-chroot
The installer SHALL build and install `yay` and `google-chrome` inside `arch-chroot` using the created non-root user's privileges before installation finishes, without requiring AUR packages to be embedded in the Live ISO.

#### Scenario: Google Chrome and yay are ready immediately after first boot
- **WHEN** the installation completes and the user logs in to KDE Plasma for the first time
- **THEN** both `yay` and `google-chrome` are already installed and executable
