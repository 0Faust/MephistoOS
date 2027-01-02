#!/usr/bin/env python3
"""Apply and persist MephistoOS monitor settings to Umbriel TOML via toml_txn.py.

Supports mode, scale, vrr (on/off), hdr (on/off), transform, position, and enabled.
Uses a detached 15s rollback watchdog on `apply` so a black screen always recovers.
"""
from __future__ import annotations

import json
import os
import re
import subprocess as sp
import sys
import tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO / "adapter"))
import toml_txn

RUNTIME_DIR = Path(os.environ.get("XDG_RUNTIME_DIR") or "/tmp")
TOKEN_FILE = RUNTIME_DIR / "mephistoos-outputs.pending-confirm"
RUNTIME_TOML = RUNTIME_DIR / "mephistoos-umbriel.toml"


def format_output_block(name: str, cfg: dict) -> str:
    lines = [f"[output.{name}]"]
    if cfg.get("off"):
        lines.append("enabled = false")
        return "\n".join(lines) + "\n"
    mode = str(cfg.get("mode") or "").strip()
    if mode:
        lines.append(f'mode = "{mode}"')
    scale = cfg.get("scale")
    if scale is not None:
        lines.append(f"scale = {float(scale):.2f}".rstrip("0").rstrip("."))
    if cfg.get("vrr") is not None:
        vrr_val = cfg["vrr"]
        if isinstance(vrr_val, bool):
            vrr_str = "always" if vrr_val else "disabled"
        else:
            vrr_str = str(vrr_val) if str(vrr_val) in ("disabled", "always", "fullscreen", "fullscreen_any") else "disabled"
        lines.append(f'vrr = "{vrr_str}"')
    if cfg.get("hdr") is not None:
        hdr_val = cfg["hdr"]
        if isinstance(hdr_val, bool):
            hdr_str = "on" if hdr_val else "off"
        else:
            hdr_str = str(hdr_val) if str(hdr_val) in ("off", "on", "auto", "fullscreen") else "off"
        lines.append(f'hdr = "{hdr_str}"')
    transform = str(cfg.get("transform") or "normal").lower()
    if transform and transform != "normal":
        lines.append(f'transform = "{transform}"')
    if cfg.get("x") is not None and cfg.get("y") is not None:
        lines.append(f"position = [{int(round(cfg['x']))}, {int(round(cfg['y']))}]")
    return "\n".join(lines) + "\n"


def output_updates(cfg: dict) -> dict:
    updates: dict[str, object] = {
        "enabled": None,
        "mode": None,
        "scale": None,
        "vrr": None,
        "hdr": None,
        "transform": None,
        "position": None,
    }
    if cfg.get("off"):
        updates["enabled"] = False
        return updates
    mode = str(cfg.get("mode") or "").strip()
    if mode:
        updates["mode"] = mode
    scale = cfg.get("scale")
    if scale is not None:
        try:
            updates["scale"] = round(float(scale), 2)
        except (TypeError, ValueError):
            pass
    vrr_val = cfg.get("vrr")
    if vrr_val is not None:
        if isinstance(vrr_val, bool):
            vrr_str = "always" if vrr_val else "disabled"
        else:
            vrr_str = str(vrr_val) if str(vrr_val) in ("disabled", "always", "fullscreen", "fullscreen_any") else "disabled"
        updates["vrr"] = vrr_str
    hdr_val = cfg.get("hdr")
    if hdr_val is not None:
        if isinstance(hdr_val, bool):
            hdr_str = "on" if hdr_val else "off"
        else:
            hdr_str = str(hdr_val) if str(hdr_val) in ("off", "on", "auto", "fullscreen") else "off"
        updates["hdr"] = hdr_str
    transform = str(cfg.get("transform") or "normal").lower()
    if transform and transform != "normal":
        updates["transform"] = transform
    if cfg.get("x") is not None and cfg.get("y") is not None:
        updates["position"] = [int(round(cfg["x"])), int(round(cfg["y"]))]
    return updates


def update_toml_outputs(text: str, outputs: dict) -> str:
    # Update or append [output.<name>] sections while keeping comments and formatting.
    for name, cfg in outputs.items():
        if not isinstance(cfg, dict):
            continue
        text = toml_txn.upsert_section_keys(text, f"output.{name}", output_updates(cfg))
    return text


def write_outputs(target: Path, outputs: dict, timeout: float = 0.0) -> dict:
    candidate = update_toml_outputs(target.read_text(encoding="utf-8"), outputs)
    return toml_txn.apply_config(target, candidate, confirm_timeout=timeout, token_file=TOKEN_FILE)


def change_outputs(cmd: str, payload: dict) -> dict:
    target = RUNTIME_TOML
    outputs = payload.get("outputs")
    with toml_txn.locked(TOKEN_FILE):
        pending = TOKEN_FILE.read_text().strip() if TOKEN_FILE.exists() else None
        if cmd in ("confirm", "revert"):
            if not pending or payload.get("token", pending) != pending:
                return {"ok": False, "expired": True, "error": "Monitor preview is no longer active"}
            if cmd == "revert":
                if not re.fullmatch(r"[0-9]+-[0-9]+", pending):
                    raise ValueError("Invalid monitor preview token")
                backup = toml_txn.state_backups_dir() / f"{target.name}.bak.{pending}"
                with toml_txn.locked(target):
                    toml_txn.restore_backup(target, backup)
                    toml_txn.reload_compositor(toml_txn.DEFAULT_UMBRIEL, target)
            elif payload.get("persist"):
                if not isinstance(outputs, dict) or not outputs:
                    raise ValueError("No confirmed outputs provided")
                result = write_outputs(toml_txn.desktop_toml_path(), outputs)
                if not result["ok"]:
                    return result
            return toml_txn.confirm_change(TOKEN_FILE, pending)
        if cmd not in ("apply", "save"):
            raise ValueError(f"Unknown monitor command: {cmd}")
        if not isinstance(outputs, dict) or not outputs:
            raise ValueError("No outputs provided")
        if pending:
            return {"ok": False, "error": "A monitor preview is awaiting confirmation"}
        if cmd == "save":
            return write_outputs(toml_txn.desktop_toml_path(), outputs)
        if not target.is_file():
            return {"ok": False, "error": "Live Umbriel session configuration is unavailable"}
        return write_outputs(target, outputs, timeout=15.0)


def configured_mode(name: str) -> str:
    try:
        cfg = tomllib.loads(RUNTIME_TOML.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return ""
    return str(cfg.get("output", {}).get(name, {}).get("mode") or "")


def hold_rate(payload: dict) -> dict:
    """Hold a mode over the config file (off the charger), or let go of it with mode "".

    A runtime override: the file keeps the user's own mode, and a config reload does not end it.
    """
    name = str(payload.get("output") or "")
    mode = str(payload.get("mode") or "")
    if not re.fullmatch(r"[A-Za-z0-9_-]+", name) or not re.fullmatch(r"(\d+x\d+@\d+(\.\d+)?)?", mode):
        raise ValueError("Invalid output or mode")
    sock = toml_txn.discover_umbriel_socket()
    if not sock:
        return {"ok": False, "error": "No running Umbriel session"}
    umbriel = toml_txn.DEFAULT_UMBRIEL
    env = {**toml_txn.umbriel_env(umbriel), "UMBRIEL_SOCKET": sock}
    key = f"output.{name}.mode"

    def config(*args: str) -> sp.CompletedProcess:
        return sp.run([str(umbriel), "config", *args], env=env, capture_output=True, text=True, timeout=10)

    try:
        now = json.loads(config("get", key, "--json").stdout)
    except ValueError:  # no mode for this output anywhere
        now = {}
    held = now.get("value") if now.get("override") else None
    res = None
    if mode and held != mode:
        res = config("set", key, json.dumps(mode))
    elif not mode and held is not None:
        res = config("unset", key)
    if res is not None and res.returncode:
        return {"ok": False, "error": (res.stderr or res.stdout).strip()}
    return {"ok": True, "held": bool(mode), "configured": configured_mode(name)}


def main() -> int:
    try:
        payload = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}
        if not isinstance(payload, dict) or len(sys.argv) < 2:
            raise ValueError("Expected a monitor command and a JSON object")
        result = hold_rate(payload) if sys.argv[1] == "rate" else change_outputs(sys.argv[1], payload)
    except (OSError, ValueError, RuntimeError, sp.SubprocessError) as error:
        result = {"ok": False, "error": str(error)}
    print(json.dumps(result, ensure_ascii=False))
    return 0 if result["ok"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
