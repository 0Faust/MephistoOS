"""Verify Settings sidebar, all sections, Start menu, and clean shell.log in classic & relic.

Invoked by: fish ~/MephistoOS/session/run.fish --headless --stage4b-check DIR
"""
import json
import os
from pathlib import Path
import subprocess as sp
import sys
import time


def run(*args, timeout=10):
    return sp.check_output(args, timeout=timeout)


def wait_for(step, predicate, timeout=6.0):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        res = predicate()
        if res:
            return res
        time.sleep(0.05)
    raise RuntimeError(f"{step}: условие не выполнено за {timeout:.0f} с")


def main():
    if os.environ.get("MEPHISTO_NESTED") != "1":
        sys.exit("Use session/run.fish --headless --stage4b-check DIR")
    out = Path(sys.argv[1]).resolve()
    out.mkdir(parents=True, exist_ok=False)
    repo = Path(__file__).resolve().parents[1]
    ctl = [sys.executable, repo / "adapter/mephisto-ctl.py"]
    shell_dir = os.environ["MEPHISTO_SHELL"]
    shell_log = Path(os.environ.get("MEPHISTO_SHELL_LOG", ""))

    def shell_call(*args):
        return run("qs", "-p", shell_dir, "ipc", "call", "mephistoos", *args).decode("utf-8", errors="replace").strip()

    def settings_status():
        return json.loads(shell_call("settingsStatus"))

    def shot(name):
        run("grim", str(out / f"{name}.png"))

    report = {}
    failed = False

    for theme in ("classic", "relic"):
        theme_report = {"categories": 0, "pages_checked": 0, "failed_pages": []}
        try:
            run(*ctl, "theme", theme)
            time.sleep(0.5)

            # Open Settings on "theme"
            st = settings_status()
            if not st["open"]:
                shell_call("settings", "theme")
            else:
                shell_call("settings", "theme")
                time.sleep(0.2)
                if not settings_status()["open"]:
                    shell_call("settings", "theme")

            def _open_with_categories():
                s = settings_status()
                return s if (s["open"] and len(s["categories"]) >= 8) else None

            st = wait_for(
                f"{theme}: окно настроек открыто и боковая панель заполнена",
                _open_with_categories,
            )
            theme_report["categories"] = len(st["categories"])
            theme_report["viewId"] = st["viewId"]

            # Verify "theme" loaded (not stuck on account)
            def _theme_page_loaded():
                s = settings_status()
                return s if (s["page"] == "theme" and s["pageUp"]) else None

            st = wait_for(
                f"{theme}: раздел theme загружен",
                _theme_page_loaded,
            )
            time.sleep(0.3)
            shot(f"settings-{theme}")

            # Open EVERY page in EVERY category and assert it loads (pageUp === true)
            seen = set()
            for cat in st["categories"]:
                for page_id in cat["pages"]:
                    if page_id in seen:
                        continue
                    seen.add(page_id)
                    if settings_status()["page"] != page_id:
                        shell_call("settings", page_id)
                    try:
                        def _page_loaded(pid=page_id):
                            s = settings_status()
                            return s["open"] and s["page"] == pid and s["pageUp"]

                        wait_for(
                            f"{theme}: раздел {page_id} загружен",
                            _page_loaded,
                            timeout=4.0,
                        )
                        theme_report["pages_checked"] += 1
                    except Exception as err:
                        theme_report["failed_pages"].append({"page": page_id, "error": str(err)})
                        failed = True

            # Close Settings
            if settings_status()["open"]:
                shell_call("settings", "")
                wait_for(f"{theme}: окно настроек закрылось", lambda: not settings_status()["open"])

            # Open Start menu and capture screenshot
            shell_call("startMenu", "")
            time.sleep(0.5)
            shot(f"start-{theme}")
            shell_call("startMenu", "")
            time.sleep(0.3)

            if theme_report["failed_pages"]:
                theme_report["status"] = "failed"
            else:
                theme_report["status"] = "passed"
        except Exception as err:
            theme_report["status"] = "failed"
            theme_report["error"] = str(err)
            failed = True
        report[f"settings_{theme}"] = theme_report

    # Check shell.log for QML runtime errors
    log_errors = []
    if shell_log.is_file():
        for line in shell_log.read_text(errors="replace").splitlines():
            if any(tok in line for tok in ("ReferenceError:", "Unable to assign [undefined]", "is not a type")):
                log_errors.append(line.strip())
    report["log_errors"] = log_errors[:30]
    report["log_error_count"] = len(log_errors)
    if log_errors:
        failed = True

    (out / "summary.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(out / "summary.json")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
