"""Unit tests for archforge bootstrap installer."""

import io
import json
import sys
import tempfile
import unittest
from contextlib import redirect_stdout
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(REPO_ROOT / "scripts"))

import install  # noqa: E402
import packages  # noqa: E402


class TestPackages(unittest.TestCase):
    def test_official_packages_include_core_requirements(self) -> None:
        pkgs = packages.get_official_packages()
        for required in (
            "linux",
            "linux-lts",
            "plasma-meta",
            "sddm",
            "konsole",
            "dolphin",
            "networkmanager",
            "ufw",
            "fish",
            "sudo",
            "fcitx5",
            "fcitx5-mozc",
            "fcitx5-configtool",
            "noto-fonts-cjk",
            "otf-ipafont",
        ):
            self.assertIn(required, pkgs)

    def test_aur_packages_opt_in_fonts(self) -> None:
        default_aur = packages.get_aur_packages(include_optin_fonts=False)
        self.assertEqual(default_aur, ["google-chrome"])

        optin_aur = packages.get_aur_packages(include_optin_fonts=True)
        self.assertIn("google-chrome", optin_aur)
        self.assertIn("ttf-cica", optin_aur)
        self.assertGreater(len(optin_aur), len(default_aur))


class TestInstallHelpers(unittest.TestCase):
    def test_parse_lsblk_disks_filters_non_disks_and_zero_size(self) -> None:
        sample = json.dumps(
            {
                "blockdevices": [
                    {"name": "loop0", "path": "/dev/loop0", "size": 1024, "model": None, "type": "loop"},
                    {"name": "sr0", "path": "/dev/sr0", "size": 0, "model": "QEMU DVD", "type": "rom"},
                    {"name": "vda", "path": "/dev/vda", "size": 68719476736, "model": "QEMU HARDDISK ", "type": "disk"},
                    {"name": "nvme0n1", "path": "/dev/nvme0n1", "size": 512110190592, "model": "NVMe SSD", "type": "disk"},
                ]
            }
        )
        disks = install.parse_lsblk_disks(sample)
        self.assertEqual(len(disks), 2)
        self.assertEqual(disks[0].path, "/dev/vda")
        self.assertEqual(disks[0].size_gib, "64.0 GiB")
        self.assertEqual(disks[0].model, "QEMU HARDDISK")
        self.assertEqual(disks[1].path, "/dev/nvme0n1")

    def test_partition_path(self) -> None:
        self.assertEqual(install.partition_path("/dev/vda", 1), "/dev/vda1")
        self.assertEqual(install.partition_path("/dev/sda", 2), "/dev/sda2")
        self.assertEqual(install.partition_path("/dev/nvme0n1", 1), "/dev/nvme0n1p1")
        self.assertEqual(install.partition_path("/dev/nvme0n1", 2), "/dev/nvme0n1p2")

    def test_systemd_boot_config_sets_lts_default(self) -> None:
        loader = install.render_loader_conf()
        self.assertIn("default arch-lts.conf", loader)

        lts_entry = install.render_boot_entry(
            "Arch Linux (LTS)",
            "vmlinuz-linux-lts",
            "initramfs-linux-lts.img",
            "1234-abcd",
        )
        self.assertIn("linux   /vmlinuz-linux-lts", lts_entry)
        self.assertIn("options root=PARTUUID=1234-abcd rw", lts_entry)

    def test_safe_logger_redacts_secrets(self) -> None:
        with tempfile.TemporaryDirectory() as tmpdir:
            log_path = Path(tmpdir) / "install.log"
            logger = install.SafeLogger(log_path)
            logger.add_secret("super-secret-pw")
            buf = io.StringIO()
            with redirect_stdout(buf):
                logger.log("Creating user with password super-secret-pw")
            self.assertNotIn("super-secret-pw", buf.getvalue())
            self.assertIn("[REDACTED]", buf.getvalue())
            log_content = log_path.read_text(encoding="utf-8")
            self.assertNotIn("super-secret-pw", log_content)
            self.assertIn("[REDACTED]", log_content)

    def test_confirm_destructive_action_requires_exact_yes(self) -> None:
        disk = install.DiskInfo("/dev/vda", 64 * 1024**3, "QEMU HARDDISK")
        buf = io.StringIO()
        with redirect_stdout(buf):
            self.assertFalse(
                install.confirm_destructive_action(disk, "kosuke", "archforge", False, input_fn=lambda _: "no")
            )
            self.assertFalse(
                install.confirm_destructive_action(disk, "kosuke", "archforge", False, input_fn=lambda _: "")
            )
            self.assertTrue(
                install.confirm_destructive_action(disk, "kosuke", "archforge", False, input_fn=lambda _: "yes")
            )
        self.assertIn("/dev/vda", buf.getvalue())
        self.assertIn("64.0 GiB", buf.getvalue())
        self.assertIn("QEMU HARDDISK", buf.getvalue())

    def test_dry_run_exits_zero_without_modifying_system(self) -> None:
        buf = io.StringIO()
        with redirect_stdout(buf):
            rc = install.main(["--dry-run", "--disk", "/dev/vda", "--username", "kosuke"])
        self.assertEqual(rc, 0)
        self.assertIn("[DRY RUN]", buf.getvalue())
        self.assertIn("google-chrome", buf.getvalue())


if __name__ == "__main__":
    unittest.main()
