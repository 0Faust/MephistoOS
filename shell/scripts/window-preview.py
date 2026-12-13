"""Read one scaled Umbriel toplevel frame for a QML thumbnail."""
import base64
import subprocess
import sys

try:
    png = subprocess.check_output(["grim", "-s", "0.25", "-T", sys.argv[1], "-"],
                                  stderr=subprocess.DEVNULL, timeout=1.2)
except (OSError, subprocess.SubprocessError):
    sys.exit(1)
if png.startswith(b"\x89PNG\r\n\x1a\n"):
    print("data:image/png;base64," + base64.b64encode(png).decode("ascii"))
