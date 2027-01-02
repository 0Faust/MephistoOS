"""The windows' and the desks' animations: every theme has its own, "As the theme" follows it."""
import importlib.util
import os
import re
import sys
import tempfile
import tomllib
import unittest
from pathlib import Path
from unittest import mock

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn

SHADERS = REPO / "session/shaders"
THEMES = ("classic", "relic", "mephisto", "serp", "mosaic")


def script(name):
    spec = importlib.util.spec_from_file_location(name.replace("-", "_"), REPO / "shell/scripts" / f"{name}.py")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class ThemeAnims(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        (self.root / "state").mkdir()
        env = mock.patch.dict(os.environ, {"MEPHISTO_CONFIG_DIR": str(self.root / "cfg"), "MEPHISTO_STATE_DIR": str(self.root / "state"), "MEPHISTO_ADAPTER_DIR": str(self.root / "state")})
        env.start()
        self.addCleanup(env.stop)

    def shown(self, role):
        return (self.root / f"cfg/shaders/theme_{role}/shader.glsl").read_bytes()

    def test_every_theme_has_its_own_three(self):
        self.assertEqual(set(toml_txn.THEME_ANIMS), set(THEMES))
        for role in ("win_in", "win_out", "ws"):
            texts = {(SHADERS / toml_txn.THEME_ANIMS[t][role] / "shader.glsl").read_text() for t in THEMES}
            self.assertEqual(len(texts), 5, role)
            for text in texts:
                self.assertIn("vec4 animation(vec2 uv)", text)
                self.assertEqual("umbriel_sample_incoming" in text, role == "ws")
                # a swipe drags the progress, the linear clock would run away from it
                self.assertNotIn("umbriel_linear_progress", text)

    def test_as_the_theme_follows_the_theme(self):
        (self.root / "state/theme.json").write_text('{"theme": "relic"}')
        toml_txn.desktop_toml_path()
        self.assertEqual(self.shown("ws"), (SHADERS / "relic_ws/shader.glsl").read_bytes())
        self.assertTrue(toml_txn.use_theme_shaders(self.root / "cfg", "serp"))
        self.assertFalse(toml_txn.use_theme_shaders(self.root / "cfg", "serp"))
        self.assertEqual(self.shown("win_in"), (SHADERS / "serp_win/shader.glsl").read_bytes())
        self.assertFalse(list((self.root / "cfg").rglob("*.tmp")))

    def test_a_theme_not_known_yet_keeps_the_last(self):
        toml_txn.desktop_toml_path()
        self.assertEqual(self.shown("ws"), (SHADERS / "classic_ws_switch/shader.glsl").read_bytes())
        toml_txn.use_theme_shaders(self.root / "cfg", "mosaic")
        toml_txn.desktop_toml_path()
        self.assertEqual(self.shown("ws"), (SHADERS / "mosaic_ws/shader.glsl").read_bytes())

    def test_a_fresh_install_follows_the_theme(self):
        conf = tomllib.loads((REPO / "session/umbriel-desktop.toml").read_text())
        for key, effect in (("windows_in", "theme_win_in"), ("windows_out", "theme_win_out"), ("workspaces", "theme_ws")):
            self.assertEqual(conf["animation"][key]["effect"], effect)
            self.assertEqual(conf["animation"][key]["curve"], "linear")
            self.assertIn(effect, conf["effects"]["preset"])

    def test_the_settings_write_and_read_every_choice(self):
        win, desk = script("window-anim"), script("workspace-anim")
        seen = []
        ok = lambda target, text, **k: (target.write_text(text), seen.append(text), {"ok": True})[2]
        with mock.patch.object(toml_txn, "apply_config", ok):
            for name in ("theme", *THEMES):
                for kind in ("open", "close"):
                    win.set_anim(kind, name, 2)
                    got = win.read_state()[kind]
                    self.assertEqual((got["preset"], got["speed"], got["stale"]), (name, 2.0, False))
                ws = "burn" if name == "mephisto" else name
                desk.apply_preset(ws, 1)
                got = desk.read_state()
                self.assertEqual((got["preset"], got["speed"], got["old"]), (ws, 1.0, False))
                conf = tomllib.loads(seen[-1])
                for preset in conf["effects"]["preset"].values():
                    self.assertTrue((self.root / "cfg" / preset["shader"]).is_file(), preset["shader"])

    def test_an_earlier_shader_is_told_from_the_new(self):
        win, desk = script("window-anim"), script("workspace-anim")
        text = win.TARGET.read_text()
        for effect, old, curve in (("theme_ws", "mephisto_burn", "silk"), ("theme_win_in", "classic_win_in", "ease-out-cubic")):
            text = re.sub(rf'effect = "{effect}"', f'effect = "{old}"', text)
        win.TARGET.write_text(text.replace('curve = "linear"', 'curve = "silk"'))
        self.assertTrue(win.read_state()["open"]["stale"])
        self.assertEqual((desk.read_state()["preset"], desk.read_state()["old"]), ("burn", True))

    def test_the_lists_name_every_theme(self):
        for file, names in (("WindowAnim", ("theme", *THEMES)), ("WorkspaceAnim", ("theme", "classic", "relic", "burn", "serp", "mosaic"))):
            text = (REPO / f"shell/services/{file}.qml").read_text()
            for name in names:
                self.assertEqual(text.count(f'"id": "{name}"'), 2 if file == "WindowAnim" else 1, name)


if __name__ == "__main__":
    unittest.main()
