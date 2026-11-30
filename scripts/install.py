#!/usr/bin/env python3
"""Bootstrap installer for archforge executed from the official Arch Linux Live ISO."""

from __future__ import annotations

import argparse
import dataclasses
import getpass
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Callable, Sequence

REPO_ROOT = Path(__file__).resolve().parent.parent
if str(Path(__file__).resolve().parent) not in sys.path:
    sys.path.insert(0, str(Path(__file__).resolve().parent))

from packages import get_aur_packages, get_official_packages  # noqa: E402

REQUIRED_TOOLS = (
    "lsblk",
    "sgdisk",
    "mkfs.fat",
    "mkfs.ext4",
    "pacstrap",
    "genfstab",
    "arch-chroot",
    "blkid",
)

USERNAME_RE = re.compile(r"^[a-z_][a-z0-9_-]{0,31}$")


@dataclasses.dataclass(frozen=True)
class DiskInfo:
    path: str
    size_bytes: int
    model: str

    @property
    def size_gib(self) -> str:
        return f"{self.size_bytes / (1024 ** 3):.1f} GiB"


def redact_secrets(text: str, secrets: Sequence[str]) -> str:
    """Replace any non-empty secret strings in text with [REDACTED]."""
    result = text
    for secret in secrets:
        if secret:
            result = result.replace(secret, "[REDACTED]")
    return result


class SafeLogger:
    """Logger that redacts registered secrets before writing to stdout or a log file."""

    def __init__(self, log_file: Path | None = None) -> None:
        self.log_file = log_file
        self._secrets: list[str] = []

    def add_secret(self, secret: str) -> None:
        if secret and secret not in self._secrets:
            self._secrets.append(secret)

    def log(self, message: str) -> None:
        safe_msg = redact_secrets(message, self._secrets)
        print(safe_msg)
        if self.log_file is not None:
            self.log_file.parent.mkdir(parents=True, exist_ok=True)
            with self.log_file.open("a", encoding="utf-8") as fp:
                fp.write(safe_msg + "\n")


def parse_lsblk_disks(lsblk_json: str) -> list[DiskInfo]:
    """Parse `lsblk -J -b -d -o NAME,PATH,SIZE,MODEL,TYPE` output into DiskInfo items."""
    data = json.loads(lsblk_json)
    disks: list[DiskInfo] = []
    for dev in data.get("blockdevices", []):
        if dev.get("type") != "disk":
            continue
        size = int(dev.get("size") or 0)
        if size <= 0:
            continue
        path = dev.get("path") or f"/dev/{dev['name']}"
        model = (dev.get("model") or "Unknown Model").strip()
        disks.append(DiskInfo(path=path, size_bytes=size, model=model))
    return disks


def partition_path(disk: str, part_num: int) -> str:
    """Return the partition device path for a given disk and partition number."""
    if disk and disk[-1].isdigit():
        return f"{disk}p{part_num}"
    return f"{disk}{part_num}"


def render_loader_conf() -> str:
    """Render systemd-boot loader.conf with linux-lts as the default entry."""
    return "\n".join(
        [
            "default arch-lts.conf",
            "timeout 3",
            "console-mode max",
            "editor no",
            "",
        ]
    )


def render_boot_entry(
    title: str,
    linux_img: str,
    initramfs_img: str,
    root_partuuid: str,
) -> str:
    """Render a systemd-boot BLS entry file."""
    return "\n".join(
        [
            f"title   {title}",
            f"linux   /{linux_img}",
            f"initrd  /{initramfs_img}",
            f"options root=PARTUUID={root_partuuid} rw",
            "",
        ]
    )


def check_preflight(dry_run: bool = False) -> list[str]:
    """Check runtime prerequisites. Returns a list of error messages (empty if ok)."""
    errors: list[str] = []
    if not dry_run:
        if os.geteuid() != 0:
            errors.append("Installer must be run as root.")
        if not Path("/sys/firmware/efi").exists():
            errors.append("System is not booted in UEFI mode (/sys/firmware/efi missing).")
        for tool in REQUIRED_TOOLS:
            if shutil.which(tool) is None:
                errors.append(f"Required command not found: {tool}")
    return errors


def discover_disks() -> list[DiskInfo]:
    """Query local block devices via lsblk."""
    proc = subprocess.run(
        ["lsblk", "-J", "-b", "-d", "-o", "NAME,PATH,SIZE,MODEL,TYPE"],
        check=True,
        capture_output=True,
        text=True,
    )
    return parse_lsblk_disks(proc.stdout)


def format_disk_list(disks: Sequence[DiskInfo]) -> str:
    """Format candidate disks with index, device path, capacity, and model."""
    lines = ["Available target disks:"]
    for idx, disk in enumerate(disks, start=1):
        lines.append(f"  [{idx}] {disk.path}  ({disk.size_gib})  - {disk.model}")
    return "\n".join(lines)


def select_disk(
    disks: Sequence[DiskInfo],
    requested_disk: str | None,
    input_fn: Callable[[str], str] = input,
) -> DiskInfo:
    """Select target disk either from CLI option or interactive prompt."""
    if not disks:
        raise RuntimeError("No candidate disks found.")

    if requested_disk:
        for disk in disks:
            if disk.path == requested_disk:
                return disk
        raise ValueError(f"Requested disk '{requested_disk}' was not found in available disks.")

    print(format_disk_list(disks))
    while True:
        choice = input_fn("Select target disk number: ").strip()
        if choice.isdigit():
            idx = int(choice) - 1
            if 0 <= idx < len(disks):
                return disks[idx]
        print("Invalid selection. Please enter a valid disk number.")


def prompt_username(
    requested_username: str | None,
    input_fn: Callable[[str], str] = input,
) -> str:
    """Prompt for and validate the default non-root username."""
    if requested_username:
        if not USERNAME_RE.match(requested_username):
            raise ValueError(f"Invalid username '{requested_username}'.")
        return requested_username

    while True:
        username = input_fn("Enter username to create: ").strip()
        if USERNAME_RE.match(username):
            return username
        print("Invalid username. Use lowercase letters, digits, '-' or '_' (starting with a letter or '_').")


def prompt_password(
    password_fn: Callable[[str], str] = getpass.getpass,
) -> str:
    """Prompt for user password twice without echoing."""
    while True:
        pw1 = password_fn("Enter password for user (and root): ")
        if not pw1:
            print("Password cannot be empty.")
            continue
        pw2 = password_fn("Confirm password: ")
        if pw1 != pw2:
            print("Passwords do not match. Please try again.")
            continue
        return pw1


def build_confirmation_summary(
    disk: DiskInfo,
    username: str,
    hostname: str,
    opt_in_aur_fonts: bool,
) -> str:
    """Build the pre-destructive summary shown to the user before wiping disk."""
    aur_fonts_label = "Yes (official + AUR fonts)" if opt_in_aur_fonts else "No (official fonts only)"
    return "\n".join(
        [
            "=== Installation Summary (DESTRUCTIVE ACTION) ===",
            f"  Target Disk   : {disk.path} ({disk.size_gib}, {disk.model})",
            "  Disk Action   : WIPE ALL DATA, create GPT (1 GiB EFI + remaining ext4 /)",
            "  Bootloader    : systemd-boot (default: linux-lts, fallback: linux)",
            f"  Hostname      : {hostname}",
            f"  User          : {username} (wheel/sudo, shell: /usr/bin/fish)",
            "  Desktop / IME : KDE Plasma + SDDM + fcitx5-mozc (/etc skeleton) + ufw",
            "  AUR Packages  : yay, google-chrome",
            f"  AUR JP Fonts  : {aur_fonts_label}",
            "=================================================",
        ]
    )


def confirm_destructive_action(
    disk: DiskInfo,
    username: str,
    hostname: str,
    opt_in_aur_fonts: bool,
    input_fn: Callable[[str], str] = input,
) -> bool:
    """Display summary and require explicit 'yes' confirmation before modifying disk."""
    print(build_confirmation_summary(disk, username, hostname, opt_in_aur_fonts))
    answer = input_fn(f"Type 'yes' to erase {disk.path} and begin installation: ").strip()
    return answer == "yes"


def run_cmd(cmd: Sequence[str], logger: SafeLogger) -> None:
    """Run a subprocess command while logging the command without secrets."""
    logger.log(f"+ {' '.join(cmd)}")
    subprocess.run(cmd, check=True)


def install_system(
    disk: DiskInfo,
    username: str,
    hostname: str,
    password: str,
    opt_in_aur_fonts: bool,
    logger: SafeLogger,
) -> None:
    """Execute partitioning, pacstrap, systemd-boot config, and arch-chroot provisioning."""
    efi_part = partition_path(disk.path, 1)
    root_part = partition_path(disk.path, 2)
    mount_root = Path("/mnt")
    chroot_setup_dir = mount_root / "root" / "archforge-setup"
    pass_file_host = mount_root / "root" / ".archforge-pass"

    logger.log(f"Partitioning {disk.path} (UEFI/GPT)...")
    run_cmd(["sgdisk", "--zap-all", disk.path], logger)
    run_cmd(["sgdisk", "-n", "1:0:+1G", "-t", "1:ef00", "-c", "1:EFI", disk.path], logger)
    run_cmd(["sgdisk", "-n", "2:0:0", "-t", "2:8300", "-c", "2:ROOT", disk.path], logger)
    run_cmd(["partprobe", disk.path], logger)

    logger.log(f"Formatting {efi_part} (FAT32) and {root_part} (ext4)...")
    run_cmd(["mkfs.fat", "-F", "32", efi_part], logger)
    run_cmd(["mkfs.ext4", "-F", root_part], logger)

    logger.log("Mounting target filesystems...")
    run_cmd(["mount", root_part, str(mount_root)], logger)
    try:
        run_cmd(["mount", "--mkdir", efi_part, str(mount_root / "boot")], logger)

        official_pkgs = get_official_packages()
        logger.log(f"Installing {len(official_pkgs)} official packages via pacstrap...")
        run_cmd(["pacstrap", "-K", str(mount_root), *official_pkgs], logger)

        logger.log("Generating /etc/fstab...")
        fstab_proc = subprocess.run(
            ["genfstab", "-U", str(mount_root)],
            check=True,
            capture_output=True,
            text=True,
        )
        (mount_root / "etc" / "fstab").write_text(fstab_proc.stdout, encoding="utf-8")

        partuuid_proc = subprocess.run(
            ["blkid", "-s", "PARTUUID", "-o", "value", root_part],
            check=True,
            capture_output=True,
            text=True,
        )
        root_partuuid = partuuid_proc.stdout.strip()
        if not root_partuuid:
            raise RuntimeError(f"Failed to resolve PARTUUID for {root_part}")

        chroot_setup_dir.mkdir(parents=True, exist_ok=True)
        shutil.copy2(REPO_ROOT / "scripts" / "chroot-setup.sh", chroot_setup_dir / "chroot-setup.sh")
        os.chmod(chroot_setup_dir / "chroot-setup.sh", 0o755)
        shutil.copytree(REPO_ROOT / "configs" / "etc", chroot_setup_dir / "etc", dirs_exist_ok=True)

        pass_file_host.write_text(password, encoding="utf-8")
        os.chmod(pass_file_host, 0o600)

        aur_pkgs = get_aur_packages(include_optin_fonts=opt_in_aur_fonts)
        logger.log("Running arch-chroot provisioning...")
        run_cmd(
            [
                "arch-chroot",
                str(mount_root),
                "/root/archforge-setup/chroot-setup.sh",
                username,
                hostname,
                "/root/.archforge-pass",
                *aur_pkgs,
            ],
            logger,
        )

        logger.log("Writing systemd-boot loader and LTS-default entries...")
        loader_dir = mount_root / "boot" / "loader"
        entries_dir = loader_dir / "entries"
        entries_dir.mkdir(parents=True, exist_ok=True)
        (loader_dir / "loader.conf").write_text(render_loader_conf(), encoding="utf-8")
        (entries_dir / "arch-lts.conf").write_text(
            render_boot_entry("Arch Linux (LTS)", "vmlinuz-linux-lts", "initramfs-linux-lts.img", root_partuuid),
            encoding="utf-8",
        )
        (entries_dir / "arch.conf").write_text(
            render_boot_entry("Arch Linux", "vmlinuz-linux", "initramfs-linux.img", root_partuuid),
            encoding="utf-8",
        )
    finally:
        if pass_file_host.exists():
            pass_file_host.unlink()
        if chroot_setup_dir.exists():
            shutil.rmtree(chroot_setup_dir, ignore_errors=True)
        subprocess.run(["umount", "-R", str(mount_root)], check=False)


def parse_args(argv: Sequence[str] | None = None) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="archforge Arch Linux bootstrap installer")
    parser.add_argument("--dry-run", action="store_true", help="Print plan without modifying disks")
    parser.add_argument("--disk", help="Target disk path (e.g. /dev/vda)")
    parser.add_argument("--username", help="Username to create")
    parser.add_argument("--hostname", default="archforge", help="Target hostname (default: archforge)")
    parser.add_argument(
        "--opt-in-aur-fonts",
        action="store_true",
        help="Install curated AUR Japanese fonts in addition to official fonts",
    )
    parser.add_argument(
        "--log-file",
        type=Path,
        default=Path("/tmp/archforge-install.log"),
        help="Path to log file (default: /tmp/archforge-install.log)",
    )
    return parser.parse_args(argv)


def main(argv: Sequence[str] | None = None) -> int:
    args = parse_args(argv)
    logger = SafeLogger(None if args.dry_run else args.log_file)

    errors = check_preflight(dry_run=args.dry_run)
    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1

    if args.dry_run:
        official = get_official_packages()
        aur = get_aur_packages(include_optin_fonts=args.opt_in_aur_fonts)
        sample_disk = DiskInfo(path=args.disk or "/dev/vda", size_bytes=64 * 1024**3, model="Dry-Run Disk")
        username = args.username or "kosuke"
        print("[DRY RUN] No disks or filesystems will be modified.")
        print(build_confirmation_summary(sample_disk, username, args.hostname, args.opt_in_aur_fonts))
        print(f"Official packages ({len(official)}): {', '.join(official)}")
        print(f"AUR packages ({len(aur)}): {', '.join(aur)}")
        return 0

    disks = discover_disks()
    disk = select_disk(disks, args.disk)
    username = prompt_username(args.username)

    opt_in_aur_fonts = args.opt_in_aur_fonts
    if not opt_in_aur_fonts:
        ans = input("Install extra AUR Japanese fonts (opt-in)? [y/N]: ").strip().lower()
        opt_in_aur_fonts = ans in ("y", "yes")

    password = prompt_password()
    logger.add_secret(password)

    if not confirm_destructive_action(disk, username, args.hostname, opt_in_aur_fonts):
        logger.log("Installation aborted by user before modifying disk.")
        return 1

    install_system(
        disk=disk,
        username=username,
        hostname=args.hostname,
        password=password,
        opt_in_aur_fonts=opt_in_aur_fonts,
        logger=logger,
    )
    logger.log("Installation finished successfully. You may now reboot.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
