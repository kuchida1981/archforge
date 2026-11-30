# Spec Delta

## Purpose

Defines the CLI bootstrap installer workflow executed from an official Arch Linux Live ISO to safely provision the target system on a selected disk.

## ADDED Requirements

### Requirement: Pre-flight environment validation
The bootstrap installer SHALL verify that it is running as `root` in a UEFI-booted Live environment with required provisioning tools available before starting disk operations.

#### Scenario: Missing UEFI firmware mode
- **WHEN** the installer is launched on a non-UEFI (Legacy BIOS) environment
- **THEN** the installer exits with a clear error before modifying any disk

### Requirement: Interactive input collection with safe defaults
The bootstrap installer SHALL collect the target disk, target username, user password (confirmed twice without echoing), optional AUR Japanese font opt-in flag, and hostname via prompts or CLI options.

#### Scenario: Passwords do not match during prompt
- **WHEN** the user enters mismatched passwords during confirmation
- **THEN** the installer rejects the input and re-prompts without logging the entered password

### Requirement: Dry-run and inspection support
The bootstrap installer SHALL support a `--dry-run` mode that prints the planned partitioning, package list, and provisioning steps without modifying disks or mounting filesystems.

#### Scenario: Dry-run previews plan safely
- **WHEN** the user runs the installer with `--dry-run`
- **THEN** the installer displays the execution plan and exits without executing destructive commands
