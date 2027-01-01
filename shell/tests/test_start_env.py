#!/usr/bin/env python3
"""The shell is started in three places (the session, `mephisto restart`, the systemd unit): the
allocator's settings are the same in each, and the value from before is kept for the apps."""
import re
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
PLACES = ("session/mephistoos-session.sh", "shell/bin/mephisto", "session/systemd/mephistoos-shell.service")


class StartEnv(unittest.TestCase):
    def test_same_allocator_settings_everywhere(self):
        found = {}
        for p in PLACES:
            text = (REPO / p).read_text()
            values = re.findall(r"^\s*(?:Environment=)?MALLOC_CONF=(\S+)$", text, re.M)
            self.assertEqual(len(values), 1, p)
            self.assertIn("MEPHISTO_PRE_MALLOC_CONF=", text, p)
            found[p] = values[0]
        self.assertEqual(len(set(found.values())), 1, found)


if __name__ == "__main__":
    unittest.main()
