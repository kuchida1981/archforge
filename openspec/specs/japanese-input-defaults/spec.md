# japanese-input-defaults Specification

## Purpose

Defines system-wide Japanese locale and `/etc`-based skeleton defaults so newly created users can immediately type Japanese with `fcitx5` and `fcitx5-mozc` on first login.

## Requirements

### Requirement: Japanese locale and keyboard defaults
The installer SHALL configure `ja_JP.UTF-8` as the system locale and Japanese (`jp106` / `jp`) as the default console and XKB keyboard layout.

#### Scenario: System starts with Japanese locale and keyboard layout
- **WHEN** the installed system boots and starts a desktop or console session
- **THEN** the system locale is `ja_JP.UTF-8` and the keyboard layout defaults to Japanese (`jp106` / `jp`)

### Requirement: Fcitx5 and Mozc packages installed
The installer SHALL install `fcitx5`, `fcitx5-mozc`, and `fcitx5-configtool` on the target system.

#### Scenario: Input method components are available
- **WHEN** the installation completes
- **THEN** `fcitx5`, `fcitx5-mozc`, and `fcitx5-configtool` are installed on the target system

### Requirement: System skeleton enables Japanese input for new users
The installer SHALL place input-method defaults under `/etc` (such as `/etc/skel`, `/etc/xdg`, and environment configuration) so that any newly created user receives a working `fcitx5` + `fcitx5-mozc` setup without manual per-user configuration.

#### Scenario: Newly created user can input Japanese on first login
- **WHEN** a user account is created and logs in to the KDE Plasma session for the first time
- **THEN** `fcitx5` starts automatically with `mozc` enabled and the user can switch to Japanese input immediately

#### Scenario: Additional user created later inherits the same defaults
- **WHEN** another user account is created later with standard home directory initialization
- **THEN** the new user also inherits the Japanese input defaults from `/etc/skel` and system-wide `/etc` configuration
