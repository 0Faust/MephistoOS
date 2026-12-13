#!/usr/bin/env python3
"""Read or update Umbriel [input.*] settings in umbriel-desktop.toml transactionally.

  mephisto-input.py              -> JSON snapshot for services/InputConfig.qml
  mephisto-input.py '<json>'     -> apply changes via adapter/toml_txn.py
"""
from __future__ import annotations

import json
import sys
import tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn  # noqa: E402

TARGET = REPO / "session" / "umbriel-desktop.toml"

# Map niri-style touchpad flag/value names used by Settings UI to Umbriel TOML keys.
TP_FLAG_MAP = {
    "tap": "tap",
    "tap-and-drag": "tap_and_drag",
    "dwt": "disable_while_typing",
    "dwtp": "disable_while_typing",
    "natural-scroll": "natural_scroll",
    "left-handed": "left_handed",
    "disabled-on-external-mouse": "disable_on_external_mouse",
}
TP_VALUE_MAP = {
    "accel-speed": "sensitivity",
    "accel-profile": "accel_profile",
    "scroll-factor": "scroll_factor",
    "scroll-method": "scroll_method",
    "click-method": "click_method",
    "tap-button-map": "tap_button_map",
    "drag-lock": "drag_lock",
}
TP_ENUM_MAP = {
    "two-finger": "two_finger",
    "button-areas": "button_areas",
    "lrm": "left_right_middle",
    "lmr": "left_middle_right",
}
TP_ENUM_REV = {v: k for k, v in TP_ENUM_MAP.items()}


def read_state() -> dict:
    data = tomllib.loads(TARGET.read_text(encoding="utf-8")) if TARGET.exists() else {}
    inp = data.get("input") or {}
    kb = inp.get("keyboard") or {}
    ms = inp.get("mouse") or {}
    tp = inp.get("touchpad") or {}
    fc = inp.get("focus") or {}

    tp_flags = {
        "off": tp.get("enabled") is False,
        "tap": bool(tp.get("tap", True)),
        "tap-and-drag": bool(tp.get("tap_and_drag", True)),
        "dwt": bool(tp.get("disable_while_typing", True)),
        "natural-scroll": bool(tp.get("natural_scroll", False)),
        "left-handed": bool(tp.get("left_handed", False)),
        "disabled-on-external-mouse": bool(tp.get("disable_on_external_mouse", False)),
    }
    tp_values: dict[str, object] = {}
    for ui_k, toml_k in TP_VALUE_MAP.items():
        if toml_k in tp:
            val = tp[toml_k]
            if isinstance(val, str):
                val = TP_ENUM_REV.get(val, val)
            elif isinstance(val, dict) and "vertical" in val:
                val = val["vertical"]
            tp_values[ui_k] = val

    return {
        "loaded": TARGET.exists(),
        "layouts": str(kb.get("layout", "us")),
        "options": str(kb.get("options", "")),
        "repeatDelay": int(kb.get("repeat_delay", 600)),
        "repeatRate": int(kb.get("repeat_rate", 25)),
        "numlock": bool(kb.get("numlock_toggle", False)),
        "accelProfile": str(ms.get("accel_profile", "adaptive")),
        "accelSpeed": float(ms.get("sensitivity", 0.0)),
        "focusFollowsMouse": str(fc.get("follows_mouse", "off")) != "off",
        "naturalScroll": bool(tp.get("natural_scroll", False)),
        "touchpadOff": tp.get("enabled") is False,
        "tpFlags": tp_flags,
        "tpValues": tp_values,
    }


def apply_changes(ch: dict) -> dict:
    text = TARGET.read_text(encoding="utf-8") if TARGET.exists() else ""

    kb_upd: dict[str, object] = {}
    if "layouts" in ch:
        kb_upd["layout"] = str(ch["layouts"])
    if "options" in ch:
        kb_upd["options"] = str(ch["options"])
    if "repeatDelay" in ch:
        kb_upd["repeat_delay"] = max(0, min(10000, int(round(float(ch["repeatDelay"])))))
    if "repeatRate" in ch:
        kb_upd["repeat_rate"] = max(0, min(1000, int(round(float(ch["repeatRate"])))))
    if "numlock" in ch:
        kb_upd["numlock_toggle"] = bool(ch["numlock"])
    if kb_upd:
        text = toml_txn.upsert_section_keys(text, "input.keyboard", kb_upd)

    ms_upd: dict[str, object] = {}
    if "accelProfile" in ch and ch["accelProfile"] in ("flat", "adaptive"):
        ms_upd["accel_profile"] = ch["accelProfile"]
    if "accelSpeed" in ch:
        ms_upd["sensitivity"] = max(-1.0, min(1.0, round(float(ch["accelSpeed"]), 2)))
    if ms_upd:
        text = toml_txn.upsert_section_keys(text, "input.mouse", ms_upd)

    tp_upd: dict[str, object] = {}
    if "touchpadOff" in ch:
        tp_upd["enabled"] = not bool(ch["touchpadOff"])
    if "naturalScroll" in ch:
        tp_upd["natural_scroll"] = bool(ch["naturalScroll"])
    if isinstance(ch.get("touchpad"), dict):
        flags = ch["touchpad"].get("flags") or {}
        for k, v in flags.items():
            if k == "off":
                tp_upd["enabled"] = not bool(v)
            elif k in TP_FLAG_MAP:
                tp_upd[TP_FLAG_MAP[k]] = bool(v)
        values = ch["touchpad"].get("values") or {}
        for k, v in values.items():
            if k not in TP_VALUE_MAP:
                continue
            toml_k = TP_VALUE_MAP[k]
            if v is None:
                tp_upd[toml_k] = None
            elif isinstance(v, str):
                tp_upd[toml_k] = TP_ENUM_MAP.get(v, v)
            elif isinstance(v, (int, float)):
                if toml_k == "sensitivity":
                    tp_upd[toml_k] = max(-1.0, min(1.0, round(float(v), 2)))
                elif toml_k == "scroll_factor":
                    tp_upd[toml_k] = max(0.1, min(10.0, round(float(v), 2)))
                else:
                    tp_upd[toml_k] = v
            else:
                tp_upd[toml_k] = v
    if tp_upd:
        text = toml_txn.upsert_section_keys(text, "input.touchpad", tp_upd)

    if "focusFollowsMouse" in ch:
        text = toml_txn.upsert_section_keys(
            text, "input.focus", {"follows_mouse": "sloppy" if ch["focusFollowsMouse"] else "off"}
        )

    res = toml_txn.apply_config(TARGET, text)
    if res.get("ok"):
        return {"ok": True, "message": f"сохранено ♡ (бэкап: {res.get('backup', '')})"}
    return {"ok": False, "message": f"umbriel config validate не прошёл, откатил: {res.get('error', '')}"}


def main() -> int:
    if len(sys.argv) < 2:
        print(json.dumps(read_state(), ensure_ascii=False))
        return 0
    ch = json.loads(sys.argv[1])
    res = apply_changes(ch)
    print(res["message"])
    return 0 if res.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
