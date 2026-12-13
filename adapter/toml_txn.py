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
from pathlib import Path
import shutil
import subprocess as sp
import sys
import tempfile
import time


DEFAULT_UMBRIEL = Path.home() / "umbriel-ae24886b/build/umbriel"
DEFAULT_LIB = Path.home() / "mephisto-build-deps/wlroots020/usr/lib"


def umbriel_env() -> dict[str, str]:
    env = os.environ.copy()
    if DEFAULT_LIB.is_dir():
        prev = env.get("LD_LIBRARY_PATH", "")
        env["LD_LIBRARY_PATH"] = f"{DEFAULT_LIB}:{prev}" if prev else str(DEFAULT_LIB)
    return env


def validate_toml(umbriel_bin: Path, candidate: Path) -> tuple[bool, str]:
    res = sp.run(
        [str(umbriel_bin), "config", "validate", "-c", str(candidate)],
        env=umbriel_env(),
        capture_output=True,
        text=True,
        timeout=10,
    )
    output = (res.stdout + "\n" + res.stderr).strip()
    return res.returncode == 0, output


def reload_compositor(umbriel_bin: Path) -> None:
    if not os.environ.get("UMBRIEL_SOCKET"):
        return
    sp.run(
        [str(umbriel_bin), "msg", "config-reload"],
        env=umbriel_env(),
        capture_output=True,
        text=True,
        timeout=5,
    )


def apply_config(
    target: Path,
    candidate_text: str,
    umbriel_bin: Path = DEFAULT_UMBRIEL,
    confirm_timeout: float = 0.0,
    token_file: Path | None = None,
) -> dict:
    target = target.resolve()
    target.parent.mkdir(parents=True, exist_ok=True)
    lock_path = target.with_suffix(target.suffix + ".lock")

    with lock_path.open("w", encoding="utf-8") as lock_fh:
        fcntl.flock(lock_fh.fileno(), fcntl.LOCK_EX)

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

        try:
            ok, detail = validate_toml(umbriel_bin, tmp_path)
            if not ok:
                tmp_path.unlink(missing_ok=True)
                return {"ok": False, "stage": "validate", "error": detail}

            backup_path: Path | None = None
            if target.exists():
                backup_path = target.with_name(f"{target.name}.bak.{int(time.time())}")
                shutil.copy2(target, backup_path)

            os.replace(tmp_path, target)
            reload_compositor(umbriel_bin)

            result = {
                "ok": True,
                "target": str(target),
                "backup": str(backup_path) if backup_path else "",
                "detail": detail,
            }

            if confirm_timeout > 0 and backup_path is not None:
                tok = token_file or target.with_suffix(".pending-confirm")
                token_val = f"{os.getpid()}-{time.time_ns()}"
                tok.write_text(token_val, encoding="utf-8")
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
            return result
        except Exception as err:
            tmp_path.unlink(missing_ok=True)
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
    if not token_file.exists():
        return 0
    if token_file.read_text(encoding="utf-8").strip() != token:
        return 0
    # Confirmation never arrived: atomically roll back to backup.
    if backup.exists():
        shutil.copy2(backup, target)
        reload_compositor(umbriel_bin)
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
        res = confirm_change(args.token_file, args.token)
        print(json.dumps(res, ensure_ascii=False))
        return 0 if res.get("ok") else 1
    if args.cmd == "watchdog":
        return run_watchdog(args.target, args.backup, args.token_file, args.token, args.timeout, args.umbriel)
    return 2


if __name__ == "__main__":
    raise SystemExit(main())
