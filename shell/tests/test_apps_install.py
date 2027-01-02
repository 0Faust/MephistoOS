"""The AUR on a system without the build tools (a fresh Arch): they come before the helper is used."""
import importlib.util
import unittest
from pathlib import Path
from unittest import mock

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/apps-install.py"
spec = importlib.util.spec_from_file_location("apps_install", SCRIPT)
apps = importlib.util.module_from_spec(spec)
spec.loader.exec_module(apps)


class Aur(unittest.TestCase):
    def asked(self, helper, tools):
        """the packages pacman is asked for"""
        calls = []
        with mock.patch.object(apps, "aur_helper", return_value=helper), \
             mock.patch.object(apps, "pacman_has", return_value=True), \
             mock.patch.object(apps, "pacman_installed", side_effect=lambda names: tools), \
             mock.patch.object(apps, "root", side_effect=lambda *a: list(a)), \
             mock.patch.object(apps, "say"), \
             mock.patch.object(apps.subprocess, "run", side_effect=lambda cmd, **k: calls.append(cmd)):
            apps.ensure_paru()
        return [name for cmd in calls for name in cmd if not name.startswith("-") and name not in ("pacman",)]

    def test_build_tools_come_first(self):
        self.assertEqual(self.asked("paru", tools=False), ["base-devel"])
        self.assertEqual(sorted(self.asked("", tools=False)), ["base-devel", "paru"])

    def test_nothing_when_there(self):
        self.assertEqual(self.asked("yay", tools=True), [])


if __name__ == "__main__":
    unittest.main()
