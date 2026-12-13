#!/usr/bin/env python3
"""List or edit Umbriel keybindings in session/umbriel-desktop.toml (Settings → Shortcuts).

  keybinds.py                   -> JSON {"file", "profile", "theme", "binds": [...], "sections": [...]}
      bind: {"id", "line", "key", "action", "title", "props", "section", "editable"}
  keybinds.py '<json ops>'      -> apply a list of operations via adapter/toml_txn.py, print {"ok"} / {"error"}
      {"op": "set", "id": 12, "key": "Mod+Shift+T"}
      {"op": "set", "id": 12, "action": "spawn kitty", "title": "..."}
      {"op": "delete", "id": 12}
      {"op": "add", "key": "Mod+Alt+K", "action": "spawn kitty", "title": "..."}
"""
from __future__ import annotations

import json
import re
import sys
import tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn  # noqa: E402

TARGET = REPO / "session" / "umbriel-desktop.toml"
SECTION_RE = re.compile(r"^\s*#\s*[─—-]{2,}\s*(.+?)\s*[─—-]{2,}\s*$")
HEADER_RE = re.compile(r"^\s*\[([^\[\]]+)\]\s*(?:#.*)?$")
BIND_LINE_RE = re.compile(r"""^\s*(?:"([^"]+)"|'([^']+)'|([A-Za-z0-9_-]+))\s*=\s*(.+?)\s*$""")
KEY_OK = re.compile(r"^(?:(?:Mod|Super|Win|Ctrl|Control|Shift|Alt)\+)*[A-Za-z0-9_]+$", re.I)
MY_SECTION = "# ─── MephistoOS: мои хоткеи (Настройки → Горячие клавиши) ───"
MODS = {"mod": "mod", "super": "mod", "win": "mod", "ctrl": "ctrl", "control": "ctrl", "shift": "shift", "alt": "alt"}


def normalize_action(action: str) -> str:
    """Convert any legacy niri spawn-sh / quoted-argv syntax into Umbriel's `spawn <cmd>`."""
    act = str(action or "").strip()
    if act.startswith("spawn-sh "):
        rest = act[len("spawn-sh "):].strip()
        if len(rest) >= 2 and rest[0] == '"' and rest[-1] == '"':
            try:
                rest = json.loads(rest)
            except ValueError:
                rest = rest[1:-1]
        return f"spawn {rest}"
    if act.startswith('spawn "'):
        # Convert `spawn "gtk-launch" "kitty"` -> `spawn gtk-launch kitty`
        import shlex
        try:
            parts = shlex.split(act[len("spawn "):])
            return "spawn " + " ".join(shlex.quote(p) for p in parts)
        except ValueError:
            pass
    return act


def norm_key(key: str) -> str:
    parts = key.split("+")
    mods = sorted(MODS.get(p.lower(), p.lower()) for p in parts[:-1])
    return "+".join(mods + [parts[-1].lower()])


def keybinds_span(lines: list[str]) -> tuple[int, int]:
    start = -1
    end = len(lines)
    for idx, line in enumerate(lines):
        m = HEADER_RE.match(line)
        if m:
            name = m.group(1).strip()
            if start < 0 and name == "keybinds":
                start = idx
            elif start >= 0:
                end = idx
                break
    if start < 0:
        raise ValueError("[keybinds] section not found in umbriel-desktop.toml")
    return start, end


def parse(text: str) -> tuple[list[str], tuple[int, int], list[dict], list[str]]:
    lines = text.splitlines()
    start, end = keybinds_span(lines)
    binds: list[dict] = []
    sections: list[str] = []
    section = "Umbriel"

    for idx in range(start + 1, end):
        line = lines[idx]
        sm = SECTION_RE.match(line)
        if sm:
            section = sm.group(1)
            if section not in sections:
                sections.append(section)
            continue
        stripped = line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        bm = BIND_LINE_RE.match(line)
        if not bm:
            continue
        key = bm.group(1) or bm.group(2) or bm.group(3)
        rhs = bm.group(4)
        action = rhs
        props: dict[str, object] = {}
        try:
            parsed = tomllib.loads(f'k = {rhs}\n')["k"]
            if isinstance(parsed, str):
                action = parsed
            elif isinstance(parsed, dict):
                action = str(parsed.get("action", ""))
                for pk, pv in parsed.items():
                    if pk != "action":
                        props[pk] = pv
        except Exception:
            pass
        if section not in sections:
            sections.append(section)
        binds.append({
            "id": len(binds),
            "line": idx,
            "key": key,
            "action": action,
            "title": "",
            "props": props,
            "section": section,
            "editable": True,
        })
    return lines, (start, end), binds, sections


def format_bind_line(key: str, action: str, props: dict | None = None) -> str:
    qkey = json.dumps(key, ensure_ascii=False)
    qact = json.dumps(action, ensure_ascii=False)
    if props:
        parts = [f"action = {qact}"]
        for pk, pv in props.items():
            parts.append(f"{pk} = {toml_txn.format_toml_value(pv)}")
        return f"{qkey} = {{ {', '.join(parts)} }}"
    return f"{qkey} = {qact}"


def apply_ops(text: str, ops: list[dict]) -> str:
    lines, (start, end), binds, _ = parse(text)
    by_id = {b["id"]: b for b in binds}
    used_keys = {norm_key(b["key"]): b["id"] for b in binds}
    deleted: set[int] = set()
    replaced: dict[int, str] = {}
    added: list[str] = []

    for op in ops:
        kind = op.get("op")
        if kind == "delete":
            b = by_id[int(op["id"])]
            deleted.add(b["line"])
            used_keys.pop(norm_key(b["key"]), None)
        elif kind == "set":
            b = by_id[int(op["id"])]
            new_key = str(op.get("key", b["key"])).strip()
            new_act = normalize_action(op.get("action", b["action"]))
            if not KEY_OK.match(new_key):
                raise ValueError(f"Invalid key: {new_key}")
            if not new_act:
                raise ValueError("Action cannot be empty")
            nk = norm_key(new_key)
            if nk in used_keys and used_keys[nk] != b["id"]:
                raise ValueError(f"Key already bound: {new_key}")
            used_keys.pop(norm_key(b["key"]), None)
            used_keys[nk] = b["id"]
            replaced[b["line"]] = format_bind_line(new_key, new_act, b.get("props") or None)
        elif kind == "add":
            new_key = str(op.get("key", "")).strip()
            new_act = normalize_action(op.get("action", ""))
            if not KEY_OK.match(new_key):
                raise ValueError(f"Invalid key: {new_key}")
            if not new_act:
                raise ValueError("Action cannot be empty")
            nk = norm_key(new_key)
            if nk in used_keys:
                raise ValueError(f"Key already bound: {new_key}")
            used_keys[nk] = -len(added) - 1
            added.append(format_bind_line(new_key, new_act, {"repeat": False}))
        else:
            raise ValueError(f"Unknown op: {kind}")

    out: list[str] = []
    for idx, line in enumerate(lines):
        if idx in deleted:
            continue
        out.append(replaced.get(idx, line))

    if added:
        _, end2 = keybinds_span(out)
        insert_at = end2
        while insert_at > 0 and out[insert_at - 1].strip() == "":
            insert_at -= 1
        has_my = any(l.strip() == MY_SECTION for l in out[:end2])
        block = ([] if has_my else ["", MY_SECTION]) + added
        out[insert_at:insert_at] = block

    return "\n".join(out) + "\n"


def save(ops: list[dict]) -> str:
    old = TARGET.read_text(encoding="utf-8")
    new = apply_ops(old, ops)
    if new == old:
        return "Unchanged"
    res = toml_txn.apply_config(TARGET, new)
    if not res.get("ok"):
        raise ValueError(res.get("error", "umbriel config validate failed"))
    return "Saved · " + str(res.get("backup", ""))


def main() -> int:
    try:
        if len(sys.argv) == 1:
            _, _, binds, sections = parse(TARGET.read_text(encoding="utf-8"))
            print(json.dumps({
                "file": str(TARGET),
                "profile": "umbriel",
                "theme": "MephistoOS (Umbriel)",
                "binds": binds,
                "sections": sections,
            }, ensure_ascii=False))
        else:
            ops = json.loads(sys.argv[1])
            print(json.dumps({"ok": save(ops if isinstance(ops, list) else [ops])}, ensure_ascii=False))
    except (OSError, ValueError, RuntimeError, KeyError) as error:
        print(json.dumps({"error": str(error)}, ensure_ascii=False))
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
