# destructive-operation-safety Specification

## Purpose

Defines safety guardrails for disk selection, destructive partitioning confirmation, and secret handling during installation.

## Requirements

### Requirement: Display identifying details of target disks
The installer SHALL display each candidate disk's device path, capacity, and hardware model when the user selects an installation target.

#### Scenario: User views available disks before selection
- **WHEN** the installer prompts for an installation target disk
- **THEN** each candidate disk is shown with its device path, size, and model name

### Requirement: Require explicit confirmation before destructive disk operations
The installer SHALL redisplay the selected target disk and planned destructive actions immediately prior to partitioning or formatting, and SHALL NOT proceed without explicit user confirmation.

#### Scenario: User declines final destructive confirmation
- **WHEN** the installer presents the final confirmation summary and the user declines
- **THEN** the installer aborts before modifying any disk partitions or filesystems

#### Scenario: User confirms final destructive confirmation
- **WHEN** the installer presents the final confirmation summary and the user explicitly confirms
- **THEN** the installer proceeds with partitioning and installation on the confirmed disk

### Requirement: Exclude secrets from logs and terminal output
The installer SHALL NOT write user passwords or other sensitive credentials in plaintext to log files or standard output/error.

#### Scenario: Installation logs are inspected after run
- **WHEN** an installation completes or fails and logs are reviewed
- **THEN** no plaintext user or root passwords appear in the log output
