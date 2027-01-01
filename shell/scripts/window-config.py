#!/usr/bin/env python3
"""Read or update Umbriel window layout preferences in umbriel-desktop.toml transactionally.

Preserves the JSON interface expected by Settings → Windows:
  window-config.py                 -> JSON with current values
  window-config.py '<json>'        -> apply changes (gaps, center, defaultWidth, presets, frame, ...)
"""
from __future__ import annotations

import json
import re
import sys
import tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "adapter"))
import keybinds as shortcuts
import toml_txn

TARGET = toml_txn.desktop_toml_path()
IPC_ACTION = 'spawn qs -p "$MEPHISTO_SHELL" ipc call mephistoos '
BINDINGS = {
    "streamAngel": {"Mod+Alt+A": IPC_ACTION + "streamer view"},
    "lens": {
        "Mod+Alt+Equal": IPC_ACTION + "lens in",
        "Mod+Alt+Minus": IPC_ACTION + "lens out",
        "Mod+Alt+0": IPC_ACTION + "lens close",
    },
}
CENTER_TO_TOML = {"never": "never", "always": "always", "on-overflow": "on_overflow"}
CENTER_FROM_TOML = {v: k for k, v in CENTER_TO_TOML.items()}
RULE_START = "# >>> mephistoos desktop windows\n"
RULE_END = "# <<< mephistoos desktop windows\n"
TASKMGR_START = "# >>> mephistoos task manager: "
TASKMGR_END = "# <<< mephistoos task manager\n"
PLACE_START = "# >>> mephistoos place: "
PLACE_END = "# <<< mephistoos place\n"
DESKTOP_RULE = (
    RULE_START
    + "[[window_rule]]\n"
    + 'match.app_id = ".*"\n'
    + "default_floating = true\n"
    + 'title_bar = "on"\n'
    + RULE_END
)


def set_desktop_rule(text: str, on: bool) -> str:
    """Add or remove the marked window_rule that makes new windows float with title bars."""
    start = text.find(RULE_START)
    if start >= 0:
        end = text.find(RULE_END, start)
        if end >= 0:
            end += len(RULE_END)
            text = text[:start].rstrip("\n") + ("\n\n" + text[end:].lstrip("\n") if text[end:].strip() else "\n")
        else:
            text = text[:start].rstrip("\n") + "\n"
    if not on:
        return text
    prefix = "" if not text or text.endswith("\n\n") else ("\n" if text.endswith("\n") else "\n\n")
    return text + prefix + DESKTOP_RULE


def taskmgr_spec(text: str) -> dict | None:
    """The task manager's rule as the shell asked for it, or None."""
    for line in text.splitlines():
        if line.startswith(TASKMGR_START):
            try:
                spec = json.loads(line[len(TASKMGR_START):])
            except ValueError:
                return None
            return spec if isinstance(spec, dict) else None
    return None


def set_taskmgr_rule(text: str, spec: dict | None) -> str:
    """The marked window_rule that floats the task manager at its size and place; None removes it."""
    start = text.find(TASKMGR_START)
    if start >= 0:
        end = text.find(TASKMGR_END, start)
        tail = text[end + len(TASKMGR_END):].lstrip("\n") if end >= 0 else ""
        text = text[:start].rstrip("\n") + ("\n\n" + tail if tail else "\n")
    if spec is None:
        return text
    ids = spec.get("appIds") if isinstance(spec, dict) else None
    if not ids or not all(isinstance(i, str) and i and not any(c in i for c in "\r\n") for i in ids):
        raise ValueError("taskmgr needs appIds")
    sizes = [re.fullmatch(r"(fixed|proportion) (\d+(?:\.\d+)?)", str(spec.get(k))) for k in ("width", "height")]
    if not all(sizes) or sizes[0][1] != sizes[1][1]:
        raise ValueError("invalid task manager size")
    w, h = (float(m[2]) for m in sizes)
    if sizes[0][1] == "fixed":
        if not (200 <= w <= 7680 and 200 <= h <= 4320):
            raise ValueError("task manager size out of range")
        size = f"default_floating_size_px = {{ width = {int(w)}, height = {int(h)} }}"
    else:
        if not (0 < w <= 1 and 0 < h <= 1):
            raise ValueError("task manager size out of range")
        size = f"default_floating_size = {{ width = {w}, height = {h} }}"
    lines = [
        TASKMGR_START + json.dumps(spec, ensure_ascii=False, separators=(",", ":")),
        "[[window_rule]]",
        f"match.app_id = {json.dumps('^(' + '|'.join(re.escape(i) for i in ids) + ')$', ensure_ascii=False)}",
        "default_floating = true",
        size,
    ]
    if spec.get("place") == "corner":
        lines.append('default_position = { x = 12, y = 12, anchor = "bottom_right" }')
    prefix = "" if not text else "\n" if text.endswith("\n") else "\n\n"
    return text + prefix + "\n".join(lines) + "\n" + TASKMGR_END


def set_place_rule(text: str, place: dict) -> str:
    """Add, update, or remove a marked window_rule that pins an app to an output/workspace."""
    if not isinstance(place, dict):
        raise ValueError("place must be an object")
    app_id = place.get("app_id")
    if not isinstance(app_id, str) or not app_id.strip() or any(c in app_id for c in "\r\n"):
        raise ValueError("place needs app_id")
    app_id = app_id.strip()
    lines = text.splitlines(keepends=True)
    kept: list[str] = []
    skip = False
    for line in lines:
        if line.startswith(PLACE_START):
            try:
                meta = json.loads(line[len(PLACE_START):].strip())
            except ValueError:
                meta = {}
            if isinstance(meta, dict) and meta.get("app_id") == app_id:
                skip = True
                continue
        if skip:
            if line.strip() == PLACE_END.strip():
                skip = False
            continue
        kept.append(line)
    text = "".join(kept).rstrip("\n")
    if place.get("clear"):
        return text + "\n" if text else ""

    output = place.get("output") if isinstance(place.get("output"), str) else ""
    workspace_name = place.get("workspace_name") if isinstance(place.get("workspace_name"), str) else ""
    workspace = place.get("workspace")
    if isinstance(workspace, bool) or not isinstance(workspace, int) or not 1 <= workspace <= 64:
        workspace = None
    floating = bool(place.get("floating"))
    meta = {
        "app_id": app_id,
        "output": output,
        "workspace": workspace,
        "workspace_name": workspace_name or None,
        "floating": floating,
    }
    fields = ["[[window_rule]]", f"match.app_id = {json.dumps('^' + re.escape(app_id) + '$', ensure_ascii=False)}"]
    if output:
        fields.append(f"default_output = {json.dumps(output, ensure_ascii=False)}")
    if workspace_name:
        fields.append(f"default_workspace = {json.dumps(workspace_name, ensure_ascii=False)}")
    elif workspace is not None:
        fields.append(f"default_workspace = {workspace}")
    fields.append(f"default_floating = {'true' if floating else 'false'}")
    block = PLACE_START + json.dumps(meta, ensure_ascii=False, separators=(",", ":")) + "\n" + "\n".join(fields) + "\n" + PLACE_END
    prefix = "\n\n" if text and not text.endswith("\n\n") else ""
    return text + prefix + block


def _parse_fraction(w: str) -> float | None:
    m = re.match(r"^proportion\s+(0?\.\d+|1(?:\.0+)?)$", str(w).strip())
    if m:
        return max(0.1, min(1.0, float(m.group(1))))
    return None


def _read_toml() -> tuple[str, dict]:
    text = TARGET.read_text(encoding="utf-8") if TARGET.exists() else ""
    data = tomllib.loads(text) if text else {}
    return text, data


def binding_state(entries: dict, expected: dict) -> bool | None:
    actions = {
        shortcuts.norm_key(key): value.get("action") if isinstance(value, dict) else value
        for key, value in entries.items()
    }
    matches = [actions.get(shortcuts.norm_key(key)) == action for key, action in expected.items()]
    if all(matches):
        return True
    return None if any(matches) else False


def update_bindings(text: str, changes: dict) -> str:
    binds = {shortcuts.norm_key(b["key"]): b for b in shortcuts.parse(text)[2]}
    ops = []
    for setting, expected in BINDINGS.items():
        if setting not in changes:
            continue
        for key, action in expected.items():
            bind = binds.get(shortcuts.norm_key(key))
            matches = bind is not None and bind["action"] == action
            if changes[setting] and not matches:
                ops.append({"op": "add", "key": key, "action": action})
            elif not changes[setting] and matches:
                ops.append({"op": "delete", "id": bind["id"]})
    return shortcuts.apply_ops(text, ops) if ops else text


def current() -> dict:
    text, data = _read_toml()
    layout = data.get("layout") or {}
    scrolling = layout.get("scrolling") or {}
    appearance = data.get("appearance") or {}
    shadow = appearance.get("shadow") or {}
    dim = ((data.get("animation") or {}).get("dim_unfocused") if isinstance(data.get("animation"), dict) else None) or {}
    overview = data.get("overview") or {}
    rules = data.get("window_rule") or []
    keybinds = data.get("keybinds") or {}

    presets_raw = layout.get("extent_presets") or [0.33333, 0.5, 0.66667]
    presets = [f"proportion {round(float(x), 5)}" for x in presets_raw if isinstance(x, (int, float))]
    def_frac = float(scrolling.get("default_extent_fraction", 0.5))
    bw = int(appearance.get("border_width", 2))
    frame = "none" if bw == 0 else "all"
    desktop_rule = any(
        isinstance(r, dict) and r.get("default_floating") is True and r.get("title_bar") == "on"
        and isinstance(r.get("match"), dict) and r["match"].get("app_id") == ".*"
        for r in rules
    )

    places: dict[str, object] = {}
    for line in text.splitlines():
        if not line.startswith(PLACE_START):
            continue
        try:
            meta = json.loads(line[len(PLACE_START):].strip())
        except ValueError:
            continue
        if not isinstance(meta, dict) or not isinstance(meta.get("app_id"), str):
            continue
        idx = meta.get("workspace")
        places[meta["app_id"]] = {
            "output": meta.get("output") or "",
            "workspace": meta.get("workspace_name") or None,
            "workspace_idx": (int(idx) - 1) if isinstance(idx, int) and not isinstance(idx, bool) and idx > 0 else 0,
            "floating": bool(meta.get("floating")),
        }

    binds_blob = json.dumps(keybinds)
    return {
        "gaps": float(layout.get("gap", 8)),
        "center": CENTER_FROM_TOML.get(str(scrolling.get("center_focused", "never")), "never"),
        "defaultWidth": f"proportion {round(def_frac, 5)}",
        "presets": presets,
        "frame": frame,
        "pixelCorners": int(appearance.get("corner_radius", 4)) == 0,
        "pixelShadow": bool(shadow.get("enabled", False)),
        "pixelOverview": not bool(overview.get("background_blur", True)),
        "inactiveDim": bool(dim.get("enabled", True)) and float(dim.get("dim", 0)) > 0,
        "floatAll": desktop_rule,
        "apps": {},
        "taskmgr": taskmgr_spec(text),
        "places": places,
        "alttab": "switchWindow" in binds_blob,
        "lens": binding_state(keybinds, BINDINGS["lens"]),
        "quit": "game off" in binds_blob,
        "streamAngel": binding_state(keybinds, BINDINGS["streamAngel"]),
        "chalk": "chalk" in binds_blob,
        "peek": "showDesktop" in binds_blob,
    }


def apply(changes: dict) -> None:
    allowed = {"gaps", "center", "defaultWidth", "presets", "frame", "pixelCorners",
               "pixelShadow", "pixelOverview", "inactiveDim", "floatAll", "place", "taskmgr", *BINDINGS}
    unsupported = changes.keys() - allowed
    if unsupported:
        raise ValueError("Unsupported Umbriel window preferences: " + ", ".join(sorted(unsupported)))

    text, _ = _read_toml()
    updated = text

    layout_upd: dict[str, object] = {}
    scrolling_upd: dict[str, object] = {}
    appearance_upd: dict[str, object] = {}
    shadow_upd: dict[str, object] = {}
    dim_upd: dict[str, object] = {}
    overview_upd: dict[str, object] = {}

    if "gaps" in changes:
        g = int(changes["gaps"])
        if not 0 <= g <= 64:
            raise ValueError("gap out of range")
        layout_upd["gap"] = g

    if "center" in changes:
        c = changes["center"]
        if c not in CENTER_TO_TOML:
            raise ValueError("invalid centering")
        scrolling_upd["center_focused"] = CENTER_TO_TOML[c]

    if "defaultWidth" in changes:
        frac = _parse_fraction(changes["defaultWidth"])
        if frac is not None:
            scrolling_upd["default_extent_fraction"] = round(frac, 4)

    if "presets" in changes:
        ps = [round(f, 5) for p in (changes["presets"] or []) if (f := _parse_fraction(p)) is not None]
        if ps:
            layout_upd["extent_presets"] = ps

    if "frame" in changes:
        fr = changes["frame"]
        if fr == "none":
            appearance_upd["border_width"] = 0
        elif fr == "all":
            appearance_upd["border_width"] = 2
        elif fr == "focus":
            appearance_upd["border_width"] = 3
        else:
            raise ValueError("invalid frame")

    if "pixelCorners" in changes:
        # Umbriel supports a numeric radius; MephistoOS pixel corners are square (0).
        appearance_upd["corner_radius"] = 0 if changes["pixelCorners"] else 4

    if "pixelShadow" in changes:
        shadow_upd["enabled"] = bool(changes["pixelShadow"])

    if "pixelOverview" in changes:
        overview_upd["background_blur"] = not bool(changes["pixelOverview"])

    if "inactiveDim" in changes:
        on = bool(changes["inactiveDim"])
        dim_upd["enabled"] = on
        dim_upd["dim"] = 0.35 if on else 0.0

    if "floatAll" in changes:
        updated = set_desktop_rule(updated, bool(changes["floatAll"]))

    if "taskmgr" in changes:
        updated = set_taskmgr_rule(updated, changes["taskmgr"])

    if "place" in changes:
        updated = set_place_rule(updated, changes["place"])

    if layout_upd:
        updated = toml_txn.upsert_section_keys(updated, "layout", layout_upd)
    if scrolling_upd:
        updated = toml_txn.upsert_section_keys(updated, "layout.scrolling", scrolling_upd)
    if appearance_upd:
        updated = toml_txn.upsert_section_keys(updated, "appearance", appearance_upd)
    if shadow_upd:
        updated = toml_txn.upsert_section_keys(updated, "appearance.shadow", shadow_upd)
    if dim_upd:
        updated = toml_txn.upsert_section_keys(updated, "animation.dim_unfocused", dim_upd)
    if overview_upd:
        updated = toml_txn.upsert_section_keys(updated, "overview", overview_upd)

    if changes.keys() & BINDINGS.keys():
        updated = update_bindings(updated, changes)

    if updated == text:
        print("No changes")
        return

    res = toml_txn.apply_config(TARGET, updated)
    if not res.get("ok"):
        raise RuntimeError("umbriel config validate failed, rolled back: " + str(res.get("error", ""))[-300:])
    print("Saved · " + str(res.get("backup", "")))


if __name__ == "__main__":
    if len(sys.argv) == 1:
        print(json.dumps(current(), ensure_ascii=False))
    else:
        try:
            apply(json.loads(sys.argv[1]))
        except (OSError, RuntimeError, ValueError) as exc:
            # Settings show the last line as it is: words, not a traceback
            sys.exit(str(exc))
