#!/usr/bin/env python3
"""Transactional Umbriel TOML config writer with backup, validation, and rollback.

Every GUI config write goes through:
  1. Advisory file lock (fcntl.flock)
  2. Timestamped backup of the current config
  3. Validation with `umbriel config validate -c <candidate>`
  4. Atomic os.replace()
  5. Optional monitor rollback timer: restores backup if not confirmed in time
"""
from __future__ import annotations

import argparse
import fcntl
import json
import os
import shutil
import subprocess as sp
import sys
import tempfile
import time
from contextlib import contextmanager, suppress
from pathlib import Path


def _default_umbriel() -> Path:
    configured = os.environ.get("MEPHISTO_UMBRIEL")
    if configured:
        return Path(configured)
    installed = shutil.which("umbriel")
    if installed:
        return Path(installed)
    current = Path.home() / "umbriel-current/build/umbriel"
    if current.is_file() and os.access(current, os.X_OK):
        return current
    return Path.home() / "umbriel-ae24886b/build/umbriel"


DEFAULT_UMBRIEL = _default_umbriel()
LOCAL_LIB = Path.home() / "mephisto-build-deps/wlroots020/usr/lib"
REPO_ROOT = Path(__file__).resolve().parents[1]
MAX_BACKUPS = 20


def sync_shaders(config_dir: Path) -> None:
    """Keep the config-relative shader files next to the active user config.

    umbriel-desktop.toml refers to shaders as "shaders/<name>/shader.glsl", relative to the
    config file's directory. The template lives in session/ next to session/shaders, but the
    active copy lives in ~/.config/mephistoos, so the shaders must be copied there too.
    """
    source = REPO_ROOT / "session" / "shaders"
    if not source.is_dir():
        return
    target = config_dir / "shaders"
    for item in source.rglob("*"):
        if not item.is_file():
            continue
        dest = target / item.relative_to(source)
        try:
            dest.parent.mkdir(parents=True, exist_ok=True)
            if not dest.is_file() or dest.stat().st_size != item.stat().st_size or dest.read_bytes() != item.read_bytes():
                shutil.copy2(item, dest)
        except OSError:
            pass
    use_theme_shaders(config_dir)


# What a theme plays when a window opens, closes and when the desks change. "As the theme"
# (presets theme_win_in, theme_win_out, theme_ws) is a copy of the theme's own shaders, put in
# anew when the theme changes: Umbriel watches the files and takes them for the next animation.
THEME_ANIMS = {
    "classic": {"win_in": "classic_win_in", "win_out": "classic_win_out", "ws": "classic_ws_switch"},
    "relic": {"win_in": "relic_win", "win_out": "relic_win", "ws": "relic_ws"},
    "mephisto": {"win_in": "mephisto_win_in", "win_out": "mephisto_win_out", "ws": "mephisto_burn"},
    "serp": {"win_in": "serp_win", "win_out": "serp_win", "ws": "serp_ws"},
    "mosaic": {"win_in": "mosaic_win", "win_out": "mosaic_win", "ws": "mosaic_ws"},
}


def saved_theme() -> str:
    """The theme the running adapter keeps (its theme.json); "" before the session told it one."""
    runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    state = Path(os.environ.get("MEPHISTO_ADAPTER_DIR") or f"{runtime}/mephistoos-adapter")
    try:
        theme = json.loads((state / "theme.json").read_text(encoding="utf-8")).get("theme")
    except (OSError, ValueError, AttributeError):
        theme = None
    return theme if theme in THEME_ANIMS else ""


def use_theme_shaders(config_dir: Path, theme: str | None = None) -> bool:
    """Put the theme's shaders where the theme_* presets look. True when something changed."""
    changed = False
    theme = theme or saved_theme()
    for role, name in THEME_ANIMS.get(theme, THEME_ANIMS["classic"]).items():
        source = REPO_ROOT / "session" / "shaders" / name / "shader.glsl"
        dest = config_dir / "shaders" / f"theme_{role}" / "shader.glsl"
        tmp = dest.with_suffix(f".{os.getpid()}.tmp")
        try:
            text = source.read_bytes()
            # (the theme not known yet: the last one's stay)
            if dest.is_file() and (not theme or dest.read_bytes() == text):
                continue
            dest.parent.mkdir(parents=True, exist_ok=True)
            tmp.write_bytes(text)
            os.replace(tmp, dest)
            changed = True
        except OSError:
            tmp.unlink(missing_ok=True)
    return changed


def desktop_toml_path() -> Path:
    """Active Umbriel config in MEPHISTO_CONFIG_DIR, seeded once from the repo copy."""
    config_dir = Path(os.environ.get("MEPHISTO_CONFIG_DIR") or (Path.home() / ".config" / "mephistoos"))
    target = config_dir / "umbriel-desktop.toml"
    source = REPO_ROOT / "session" / "umbriel-desktop.toml"
    sync_shaders(config_dir)
    if target.exists() or not source.is_file():
        return target
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(dir=target.parent, prefix=f".{target.name}.", suffix=".seed")
    tmp = Path(tmp_name)
    try:
        with os.fdopen(fd, "wb") as out, source.open("rb") as src:
            shutil.copyfileobj(src, out)
        shutil.copymode(source, tmp)
        try:
            os.link(tmp, target)  # atomic: never overwrite a copy another process just created
        except FileExistsError:
            pass
    finally:
        tmp.unlink(missing_ok=True)
    return target


def state_backups_dir() -> Path:
    base = Path(os.environ.get("MEPHISTO_STATE_DIR") or (Path.home() / ".local" / "state" / "mephistoos"))
    d = base / "backups"
    d.mkdir(parents=True, exist_ok=True)
    return d


def runtime_lock_dir() -> Path:
    base = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}") / "mephistoos"
    base.mkdir(parents=True, exist_ok=True)
    return base


def prune_backups(backup_dir: Path, target_name: str, keep: int = MAX_BACKUPS) -> None:
    existing = sorted(backup_dir.glob(f"{target_name}.bak.*"), key=lambda p: p.stat().st_mtime)
    for old in existing[:-keep]:
        old.unlink(missing_ok=True)


def umbriel_env(umbriel_bin: Path = DEFAULT_UMBRIEL) -> dict[str, str]:
    env = os.environ.copy()
    configured_lib = os.environ.get("MEPHISTO_UMBRIEL_LIB")
    uses_local_build = str(umbriel_bin).startswith(str(Path.home() / "umbriel-")) and "/build/umbriel" in str(umbriel_bin)
    lib_dir = Path(configured_lib) if configured_lib else LOCAL_LIB if uses_local_build else None
    if lib_dir and lib_dir.is_dir():
        prev = env.get("LD_LIBRARY_PATH", "")
        env["LD_LIBRARY_PATH"] = f"{lib_dir}:{prev}" if prev else str(lib_dir)
    return env


def validate_toml(umbriel_bin: Path, candidate: Path) -> tuple[bool, str]:
    res = sp.run(
        [str(umbriel_bin), "config", "validate", "-c", str(candidate)],
        env=umbriel_env(umbriel_bin),
        capture_output=True,
        text=True,
        timeout=10,
    )
    output = (res.stdout + "\n" + res.stderr).strip()
    return res.returncode == 0, output


def discover_umbriel_socket() -> str:
    if os.environ.get("UMBRIEL_SOCKET"):
        return os.environ["UMBRIEL_SOCKET"]
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}")
    display = os.environ.get("WAYLAND_DISPLAY")
    if display:
        candidate = runtime / f"umbriel-{display}.sock"
        if candidate.is_socket():
            return str(candidate)
    sockets = [cand for cand in runtime.glob("umbriel-*.sock") if cand.is_socket()]
    if sockets:
        newest = max(sockets, key=lambda p: p.stat().st_mtime)
        return str(newest)
    return ""


def reload_compositor(umbriel_bin: Path, target: Path | None = None) -> None:
    repo = Path(__file__).resolve().parent.parent
    mephisto_cli = repo / "shell" / "bin" / "mephisto"
    if target is not None and target.name == "umbriel-desktop.toml" and mephisto_cli.exists():
        sp.run(
            [str(mephisto_cli), "reload-umbriel"],
            capture_output=True,
            text=True,
            timeout=10,
            check=True,
        )
        return
    sock = discover_umbriel_socket()
    if not sock:
        return
    env = umbriel_env(umbriel_bin)
    env["UMBRIEL_SOCKET"] = sock
    sp.run(
        [str(umbriel_bin), "msg", "config-reload"],
        env=env,
        capture_output=True,
        text=True,
        timeout=5,
        check=True,
    )


def format_toml_value(val: object) -> str:
    if isinstance(val, bool):
        return "true" if val else "false"
    if isinstance(val, int):
        return str(val)
    if isinstance(val, float):
        return f"{val:.4f}".rstrip("0").rstrip(".") if "." in f"{val:.4f}" else str(val)
    if isinstance(val, str):
        return json.dumps(val, ensure_ascii=False)
    if isinstance(val, (list, tuple)):
        return "[" + ", ".join(format_toml_value(v) for v in val) + "]"
    return json.dumps(val, ensure_ascii=False)


def upsert_section_keys(text: str, section: str, updates: dict[str, object]) -> str:
    """Update or insert key = value pairs inside [section], preserving comments and formatting.

    Pass value=None to remove a key from the section.
    """
    import re

    lines = text.splitlines(keepends=True)
    header_re = re.compile(r"^\s*\[([^\[\]]+)\]\s*(?:#.*)?$")
    array_re = re.compile(r"^\s*\[\[[^\[\]]+\]\]\s*(?:#.*)?$")
    sec_start = -1
    sec_end = len(lines)

    for idx, line in enumerate(lines):
        if sec_start >= 0 and array_re.match(line):  # [[window_rule]] ends a section too
            sec_end = idx
            break
        m = header_re.match(line)
        if m:
            name = m.group(1).strip()
            if sec_start < 0 and name == section:
                sec_start = idx
            elif sec_start >= 0:
                sec_end = idx
                break

    if sec_start < 0:
        to_add = [f"{k} = {format_toml_value(v)}\n" for k, v in updates.items() if v is not None]
        if not to_add:
            return text
        prefix = "" if (not text or text.endswith("\n\n")) else ("\n" if text.endswith("\n") else "\n\n")
        return text + prefix + f"[{section}]\n" + "".join(to_add)

    remaining = dict(updates)
    new_body: list[str] = []
    key_re = re.compile(r"^(\s*)([A-Za-z0-9_\"'\-\.]+)(\s*=\s*)(.*)$")

    for line in lines[sec_start + 1 : sec_end]:
        m = key_re.match(line)
        if m:
            raw_key = m.group(2).strip().strip('"').strip("'")
            if raw_key in remaining:
                val = remaining.pop(raw_key)
                if val is None:
                    continue
                new_body.append(f"{m.group(1)}{m.group(2)} = {format_toml_value(val)}\n")
                continue
        new_body.append(line)

    if remaining:
        insert_at = len(new_body)
        while insert_at > 0 and new_body[insert_at - 1].strip() == "":
            insert_at -= 1
        extra = [f"{k} = {format_toml_value(v)}\n" for k, v in remaining.items() if v is not None]
        new_body[insert_at:insert_at] = extra

    return "".join(lines[: sec_start + 1] + new_body + lines[sec_end:])


@contextmanager
def locked(path: Path):
    lock_file = runtime_lock_dir() / f"{path.name}.lock"
    with lock_file.open("a") as handle:
        fcntl.flock(handle, fcntl.LOCK_EX)
        yield


def restore_backup(target: Path, backup: Path) -> None:
    with tempfile.NamedTemporaryFile(dir=target.parent, delete=False) as temp:
        tmp = Path(temp.name)
    try:
        shutil.copy2(backup, tmp)
        os.replace(tmp, target)
    finally:
        tmp.unlink(missing_ok=True)


def apply_config(
    target: Path,
    candidate_text: str,
    umbriel_bin: Path = DEFAULT_UMBRIEL,
    confirm_timeout: float = 0.0,
    token_file: Path | None = None,
    reload: bool = True,
) -> dict:
    target = target.resolve()
    target.parent.mkdir(parents=True, exist_ok=True)
    with locked(target):
        with tempfile.NamedTemporaryFile(
            "w",
            dir=str(target.parent),
            prefix=f".{target.name}.",
            suffix=".tmp",
            delete=False,
            encoding="utf-8",
        ) as tmp:
            tmp.write(candidate_text)
            tmp_path = Path(tmp.name)

        armed_token = None
        backup_path: Path | None = None
        backup_keep = False
        try:
            ok, detail = validate_toml(umbriel_bin, tmp_path)
            if not ok:
                tmp_path.unlink(missing_ok=True)
                return {"ok": False, "stage": "validate", "error": detail}

            token_val = f"{os.getpid()}-{time.time_ns()}"
            if target.exists():
                bdir = state_backups_dir()
                backup_path = bdir / f"{target.name}.bak.{token_val}"
                shutil.copy2(target, backup_path)
                # copy2 keeps the config's own date: a config restored from an archive would make
                # this the oldest backup, pruned before the rollback could use it
                os.utime(backup_path)
                prune_backups(bdir, target.name)

            result = {
                "ok": True,
                "target": str(target),
                "backup": str(backup_path) if backup_path else "",
                "detail": detail,
            }

            if confirm_timeout > 0 and backup_path is not None:
                tok = token_file or target.with_suffix(".pending-confirm")
                tok.write_text(token_val, encoding="utf-8")
                armed_token = tok
                sp.Popen(
                    [
                        sys.executable,
                        str(Path(__file__).resolve()),
                        "watchdog",
                        "--target",
                        str(target),
                        "--backup",
                        str(backup_path),
                        "--token-file",
                        str(tok),
                        "--token",
                        token_val,
                        "--timeout",
                        str(confirm_timeout),
                        "--umbriel",
                        str(umbriel_bin),
                    ],
                    stdin=sp.DEVNULL,
                    stdout=sp.DEVNULL,
                    stderr=sp.DEVNULL,
                    start_new_session=True,
                )
                result["confirm_token"] = token_val
                result["confirm_file"] = str(tok)
                result["confirm_timeout"] = confirm_timeout
            os.replace(tmp_path, target)
            if not reload:  # before the compositor starts there is nothing to reload
                return result
            try:
                reload_compositor(umbriel_bin, target)
            except Exception:
                if backup_path:
                    restored = False
                    try:
                        restore_backup(target, backup_path)
                        restored = True
                    except Exception:
                        backup_keep = True
                    if restored:
                        with suppress(Exception):
                            reload_compositor(umbriel_bin, target)
                else:
                    target.unlink(missing_ok=True)
                raise
            return result
        except Exception as err:
            if armed_token is not None:
                armed_token.unlink(missing_ok=True)
            tmp_path.unlink(missing_ok=True)
            if backup_path is not None and not backup_keep:
                backup_path.unlink(missing_ok=True)
            return {"ok": False, "stage": "apply", "error": str(err)}


def confirm_change(token_file: Path, token: str | None = None) -> dict:
    if not token_file.exists():
        return {"ok": False, "error": "no pending confirmation"}
    current = token_file.read_text(encoding="utf-8").strip()
    if token and current != token:
        return {"ok": False, "error": "token mismatch"}
    token_file.unlink(missing_ok=True)
    return {"ok": True}


def run_watchdog(target: Path, backup: Path, token_file: Path, token: str, timeout: float, umbriel_bin: Path) -> int:
    time.sleep(max(0.1, timeout))
    with locked(token_file):
        if not token_file.exists() or token_file.read_text().strip() != token:
            return 0
        try:
            with locked(target):
                restore_backup(target, backup)
                reload_compositor(umbriel_bin, target)
        finally:
            token_file.unlink(missing_ok=True)
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_apply = sub.add_parser("apply")
    p_apply.add_argument("--target", type=Path, required=True)
    p_apply.add_argument("--input", type=Path, required=True, help="candidate TOML file (or - for stdin)")
    p_apply.add_argument("--umbriel", type=Path, default=Path(os.environ.get("MEPHISTO_UMBRIEL", DEFAULT_UMBRIEL)))
    p_apply.add_argument("--confirm-timeout", type=float, default=0.0)
    p_apply.add_argument("--token-file", type=Path, default=None)

    p_confirm = sub.add_parser("confirm")
    p_confirm.add_argument("--token-file", type=Path, required=True)
    p_confirm.add_argument("--token", default=None)

    p_watch = sub.add_parser("watchdog")
    p_watch.add_argument("--target", type=Path, required=True)
    p_watch.add_argument("--backup", type=Path, required=True)
    p_watch.add_argument("--token-file", type=Path, required=True)
    p_watch.add_argument("--token", required=True)
    p_watch.add_argument("--timeout", type=float, required=True)
    p_watch.add_argument("--umbriel", type=Path, default=DEFAULT_UMBRIEL)

    args = parser.parse_args()
    if args.cmd == "apply":
        text = sys.stdin.read() if str(args.input) == "-" else args.input.read_text(encoding="utf-8")
        res = apply_config(args.target, text, args.umbriel, args.confirm_timeout, args.token_file)
        print(json.dumps(res, ensure_ascii=False))
        return 0 if res.get("ok") else 1
    if args.cmd == "confirm":
        with locked(args.token_file):
            res = confirm_change(args.token_file, args.token)
        print(json.dumps(res, ensure_ascii=False))
        return 0 if res.get("ok") else 1
    if args.cmd == "watchdog":
        return run_watchdog(args.target, args.backup, args.token_file, args.token, args.timeout, args.umbriel)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
