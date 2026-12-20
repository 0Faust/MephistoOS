#!/usr/bin/env python3
"""Render MephistoOS theme templates.

usage: render-templates.py PALETTE.json [DISABLED_IDS_COMMA_SEPARATED] [--palette JSON]

With --palette (services/ThemeExport) the palette is written to PALETTE.json first
(atomically), then rendered: the hooks that read the file see this render's palette.

Templates are listed in <shell>/templates/templates.json and in
~/.config/mephistoos/templates/*.json (user entries override by id).
Placeholders: {{key}} -> "#rrggbb", {{key.strip}} -> "rrggbb", plus
{{mode}} (light|dark), {{flavor}}, {{gtkSuffix}} ("-dark" or ""), {{shellDir}},
{{paletteFile}}, and the window-decoration keys ThemeExport adds ({{realm}},
{{decor*}}: heaven's or hell's colours for title bars and their buttons).
Entries with "terminal": true render with the palette's "term" overrides on top
(hell's colours while the demon rules, Y2K → Terminal in hell) and {{kittyExtra}};
entries with "apps": true with its "apps" overrides (GTK, Qt: Y2K → Apps in hell).
An entry with a "command" lists the files it writes in "writes" (~/ paths, {a,b}
alternatives): an update's snapshot takes them too, so «Вернуть как было» removes
or restores them (scripts/update-txn.py).
"variants" swaps an entry's template by the palette's "skin": {"goldengate": "gtk3-mac.css"}
renders the Golden Gate skin's version into the same target (services/ThemeExport.macPalette).
A target in niri's config (~/.config/niri/*.kdl: angelos.kdl — the borders, the Golden Gate
skin's window rules and Mac keys) is written as Settings → Windows writes niri's files
(window-config.py): the old one backed up to ~/.local/state/mephistoos/backups/niri-render-*,
`niri validate`, and put back if niri says no.
"""
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

SHELL = Path(__file__).resolve().parent.parent
USER = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (Path.home() / ".config/mephistoos")) / "templates"
NIRI = Path.home() / ".config/niri"
BACKUPS = Path(os.environ.get("MEPHISTO_STATE_DIR") or (Path.home() / ".local/state/mephistoos")) / "backups"


def write_umbriel_colors(pal):
    """Sync active theme border colors into MephistoOS umbriel-desktop.toml ([colors.border])."""
    repo = SHELL.parent
    sys.path.insert(0, str(repo / "adapter"))
    import toml_txn
    target = toml_txn.desktop_toml_path()
    if not target.exists():
        return False
    focused = pal.get("accent") or ""
    unfocused = pal.get("edge") or pal.get("border") or pal.get("bg2") or ""
    updates = {}
    if isinstance(focused, str) and re.fullmatch(r"#[0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?", focused):
        updates["focused"] = focused
    if isinstance(unfocused, str) and re.fullmatch(r"#[0-9a-fA-F]{6}(?:[0-9a-fA-F]{2})?", unfocused):
        updates["unfocused"] = unfocused
    if not updates:
        return False
    old = target.read_text(encoding="utf-8")
    new = toml_txn.upsert_section_keys(old, "colors.border", updates)
    if "focused" in updates:
        new = toml_txn.upsert_section_keys(new, "colors", {"accent_primary": updates["focused"]})
    if new == old:
        return False
    res = toml_txn.apply_config(target, new)
    return bool(res.get("ok"))


def load_entries():
    entries = {}
    sources = [(SHELL / "templates/templates.json", SHELL / "templates")]
    if USER.is_dir():
        sources += [(p, USER) for p in sorted(USER.glob("*.json"))]
    for path, base in sources:
        try:
            data = json.loads(path.read_text())
        except (OSError, ValueError) as e:
            print(f"skip {path}: {e}", file=sys.stderr)
            continue
        for e in data if isinstance(data, list) else [data]:
            e["_base"] = str(base)
            entries[e["id"]] = e
    return list(entries.values())


def render(text, pal, quote=None):
    def sub(m):
        key, _, mod = m.group(1).partition(".")
        val = str(pal.get(key, m.group(0)))
        val = val.lstrip("#") if mod == "strip" else val
        # values that reach `sh -c` must stay single words (the flavor comes from settings.json)
        return quote(val) if quote and not re.fullmatch(r"[\w#.-]*", val) else val
    return re.sub(r"\{\{\s*([\w.]+)\s*\}\}", sub, text)


def ensure_gtk_import(folder):
    """~/.config/gtk-{3,4}.0/gtk.css is the one file GTK reads of ours, and libadwaita apps
    (Nautilus, most of GNOME's) read nothing else — they ignore the theme name. The repository
    never shipped it (the author's came from Noctalia's days), so on a fresh install angelos.css
    was rendered and never loaded: Nautilus & co. stayed plain Adwaita. A gtk.css of the user's
    keeps its lines; the import goes on top (a Noctalia one counts as wired, switch.py swaps it)."""
    css = folder / "gtk.css"
    if css.is_symlink():
        return
    text = css.read_text() if css.exists() else ""
    if re.search(r"""@import\s+(url\()?\s*["']?(angelos|noctalia)\.css""", text):
        return
    css.write_text('@import url("angelos.css");\n' + text)
    print(f"wrote {css}")


def main():
    args = sys.argv[1:]
    text = None
    if "--palette" in args:
        i = args.index("--palette")
        text = args[i + 1]
        del args[i:i + 2]
    path = Path(args[0])
    if text is not None:
        json.loads(text)                   # a broken palette never replaces a good one
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(path.suffix + ".angelos-tmp")
        tmp.write_text(text)
        tmp.replace(path)
    sys.argv[1:] = args
    pal = json.loads(path.read_text())
    pal["gtkSuffix"] = "-dark" if pal.get("mode") == "dark" else ""
    # for the entries that run MephistoOS's own scripts on the same palette
    pal["shellDir"] = str(SHELL)
    pal["paletteFile"] = str(Path(sys.argv[1]).resolve())
    # a palette written before the browsers' bar had a colour of its own (Settings → Windows)
    pal.setdefault("browserBar", pal.get("decorHeader", pal.get("bgAlt", "#202020")))
    pal.setdefault("browserBarText", pal.get("decorText", pal.get("fg", "#fafafa")))
    # Stock and older exported palettes predate the optional floating-window rule.
    pal.setdefault("floatRules", "")
    disabled = set(filter(None, (sys.argv[2] if len(sys.argv) > 2 else "").split(",")))
    for e in load_entries():
        if e["id"] in disabled:
            continue
        try:
            p = pal
            for flag, key in (("terminal", "term"), ("apps", "apps")):
                if e.get(flag) and isinstance(pal.get(key), dict) and pal[key]:
                    p = dict(p, **pal[key])
                    p["gtkSuffix"] = "-dark" if p.get("mode") == "dark" else ""
            changed = True
            if e.get("template") or e.get("target"):
                dst = Path(os.path.expanduser(e["target"]))
                if dst.suffix == ".kdl" and NIRI in dst.resolve().parents:
                    # Never touch ~/.config/niri from MephistoOS; sync colors to Umbriel instead.
                    changed = write_umbriel_colors(p)
                    if changed:
                        print("updated umbriel-desktop.toml [colors.border]")
                elif e.get("template"):
                    src = Path(e["_base"]) / (e.get("variants") or {}).get(p.get("skin") or "", e["template"])
                    dst.parent.mkdir(parents=True, exist_ok=True)
                    out = render(src.read_text(), p)
                    changed = not dst.exists() or dst.read_text() != out
                    if changed:
                        tmp = dst.with_suffix(dst.suffix + ".angelos-tmp")
                        tmp.write_text(out)
                        tmp.replace(dst)
                        print(f"wrote {dst}")
                if dst.name == "angelos.css" and dst.parent.name in ("gtk-3.0", "gtk-4.0"):
                    ensure_gtk_import(dst.parent)
            if e.get("command"):
                subprocess.run(["sh", "-c", render(e["command"], p, shlex.quote)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10)
            if e.get("reload") and changed:
                subprocess.run(["sh", "-c", render(e["reload"], p, shlex.quote)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=10)
        except Exception as ex:  # keep going with the other templates
            print(f"{e['id']}: {ex}", file=sys.stderr)


if __name__ == "__main__":
    main()
