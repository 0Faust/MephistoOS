#!/usr/bin/env python3
"""MephistoOS private GitHub settings sync via GitHub CLI (`gh`).

Commands:
  mephisto-gh-sync.py status   JSON {gh, login, repo, has_backup, error}
  mephisto-gh-sync.py push     Push ~/.config/mephistoos settings to private <login>/mephistoos-sync
  mephisto-gh-sync.py pull     Restore settings from private <login>/mephistoos-sync (with backup)
"""
from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO_ROOT / "adapter"))
import toml_txn

CONFIG_DIR = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (Path.home() / ".config/mephistoos"))
SYNC_REPO_NAME = os.environ.get("MEPHISTO_SYNC_REPO", "mephistoos-sync")
SYNC_FILES = (
    "settings.json",
    "umbriel-desktop.toml",
    "privacy.json",
    "notes.md",
    "reminders.json",
    "snippets.json",
    "snapshots.json",
)


def run(cmd: list[str], cwd: Path | None = None, timeout: int = 30) -> subprocess.CompletedProcess:
    return subprocess.run(cmd, cwd=cwd, capture_output=True, text=True, timeout=timeout, check=False)


def gh_login() -> str:
    if not shutil.which("gh"):
        return ""
    r = run(["gh", "api", "user", "--jq", ".login"], timeout=10)
    return r.stdout.strip() if r.returncode == 0 else ""


def repo_exists(full_name: str) -> bool:
    r = run(["gh", "repo", "view", full_name, "--json", "name"], timeout=10)
    return r.returncode == 0


def cmd_status() -> int:
    has_gh = bool(shutil.which("gh"))
    if not has_gh:
        print(json.dumps({"gh": False, "login": "", "repo": "", "has_backup": False}))
        return 0
    login = gh_login()
    if not login:
        print(json.dumps({"gh": True, "login": "", "repo": "", "has_backup": False}))
        return 0
    full = f"{login}/{SYNC_REPO_NAME}"
    has_backup = repo_exists(full)
    print(json.dumps({"gh": True, "login": login, "repo": full, "has_backup": has_backup}))
    return 0


def cmd_push() -> int:
    login = gh_login()
    if not login:
        print(json.dumps({"ok": False, "error": "gh not authenticated"}))
        return 1
    full = f"{login}/{SYNC_REPO_NAME}"
    if not repo_exists(full):
        cr = run(["gh", "repo", "create", SYNC_REPO_NAME, "--private", "--description", "MephistoOS settings sync"])
        if cr.returncode != 0:
            print(json.dumps({"ok": False, "error": (cr.stderr or cr.stdout or "repo create failed").strip()}))
            return 1

    run(["gh", "auth", "setup-git"])
    with tempfile.TemporaryDirectory(prefix="mephisto-gh-push-") as td:
        work = Path(td) / "repo"
        cl = run(["gh", "repo", "clone", full, str(work)])
        if cl.returncode != 0:
            work.mkdir(parents=True, exist_ok=True)
            run(["git", "init", "-b", "main"], cwd=work)
            run(["git", "remote", "add", "origin", f"https://github.com/{full}.git"], cwd=work)

        copied = []
        for rel in SYNC_FILES:
            src = CONFIG_DIR / rel
            if src.is_file():
                shutil.copy2(src, work / rel)
                copied.append(rel)
        if not copied:
            print(json.dumps({"ok": False, "error": "no config files found to sync"}))
            return 1

        run(["git", "config", "user.name", login], cwd=work)
        run(["git", "config", "user.email", f"{login}@users.noreply.github.com"], cwd=work)
        run(["git", "add", "."], cwd=work)
        st = run(["git", "status", "--porcelain"], cwd=work)
        if st.stdout.strip():
            msg = f"sync: MephistoOS config ({time.strftime('%Y-%m-%d %H:%M')})"
            cm = run(["git", "commit", "-m", msg], cwd=work)
            if cm.returncode != 0:
                print(json.dumps({"ok": False, "error": (cm.stderr or cm.stdout).strip()}))
                return 1
            ps = run(["git", "push", "-u", "origin", "HEAD"], cwd=work, timeout=45)
            if ps.returncode != 0:
                print(json.dumps({"ok": False, "error": (ps.stderr or ps.stdout).strip()}))
                return 1
        print(json.dumps({"ok": True, "repo": full, "files": copied}))
        return 0


def cmd_pull() -> int:
    login = gh_login()
    if not login:
        print(json.dumps({"ok": False, "error": "gh not authenticated"}))
        return 1
    full = f"{login}/{SYNC_REPO_NAME}"
    if not repo_exists(full):
        print(json.dumps({"ok": False, "error": f"backup repo {full} not found"}))
        return 1

    run(["gh", "auth", "setup-git"])
    # Create local safety archive first
    backup_py = Path(__file__).resolve().parent / "mephisto-backup.py"
    if backup_py.is_file():
        run(["python3", str(backup_py), "create", "pre-gh-pull"])

    with tempfile.TemporaryDirectory(prefix="mephisto-gh-pull-") as td:
        work = Path(td) / "repo"
        cl = run(["gh", "repo", "clone", full, str(work)], timeout=45)
        if cl.returncode != 0:
            print(json.dumps({"ok": False, "error": (cl.stderr or cl.stdout).strip()}))
            return 1

        CONFIG_DIR.mkdir(parents=True, exist_ok=True)
        restored = []
        for rel in SYNC_FILES:
            src = work / rel
            if not src.is_file():
                continue
            if rel == "umbriel-desktop.toml":
                res = toml_txn.apply_config(toml_txn.desktop_toml_path(), src.read_text(encoding="utf-8"))
                if res.get("ok"):
                    restored.append(rel)
            else:
                shutil.copy2(src, CONFIG_DIR / rel)
                restored.append(rel)

        print(json.dumps({"ok": True, "repo": full, "files": restored}))
        return 0


def main() -> int:
    cmd = sys.argv[1] if len(sys.argv) > 1 else "status"
    if cmd == "status":
        return cmd_status()
    if cmd == "push":
        return cmd_push()
    if cmd == "pull":
        return cmd_pull()
    print(json.dumps({"ok": False, "error": f"unknown command: {cmd}"}))
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
