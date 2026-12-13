#!/usr/bin/env python3
"""Check PipeWire / xdg-desktop-portal screencast stack and Umbriel block_capture rules.

Usage:
  python3 ~/MephistoOS/probes/mephisto_privacy_pipewire.py
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import tomllib
from pathlib import Path

RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
RUNTIME_TOML = RUNTIME / "mephistoos-umbriel.toml"
PRIVACY_FLAG = RUNTIME / "mephistoos-privacy.on"


def service_state(unit: str) -> str:
    try:
        res = subprocess.run(
            ["systemctl", "--user", "is-active", unit],
            capture_output=True, text=True, timeout=3,
        )
        return res.stdout.strip() or "inactive"
    except Exception:
        return "unknown"


def blocked_rules(toml_path: Path) -> list[str]:
    if not toml_path.exists():
        return []
    try:
        data = tomllib.loads(toml_path.read_text(encoding="utf-8"))
        out: list[str] = []
        for rule in data.get("window_rule") or []:
            if isinstance(rule, dict) and rule.get("block_capture") is True:
                match = rule.get("match") or {}
                if isinstance(match, dict) and match.get("app_id"):
                    out.append(str(match["app_id"]))
        return out
    except Exception:
        return re.findall(r'match\.app_id\s*=\s*"([^"]+)"', toml_path.read_text(encoding="utf-8"))


def main() -> int:
    services = {
        u: service_state(u)
        for u in (
            "pipewire.service",
            "wireplumber.service",
            "xdg-desktop-portal.service",
            "xdg-desktop-portal-wlr.service",
            "xdg-desktop-portal-gtk.service",
        )
    }
    privacy_on = PRIVACY_FLAG.exists()
    rules = blocked_rules(RUNTIME_TOML)

    report = {
        "privacy_flag": privacy_on,
        "runtime_toml": str(RUNTIME_TOML),
        "block_capture_rules": rules,
        "services": services,
    }
    print(json.dumps(report, ensure_ascii=False, indent=2))
    print("\nШаги ручной проверки через PipeWire/портал:")
    print("  1. Включите приватность:  mephisto privacy on")
    print("  2. Откройте OBS → Источники → Захват экрана (PipeWire) или шаринг экрана в браузере.")
    print("  3. Убедитесь, что окна из списка (helium / Telegram / Discord / Bitwarden) чёрные в захвате,")
    print("     но видны у вас на экране.")
    print("  4. Выключите приватность: mephisto privacy off")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
