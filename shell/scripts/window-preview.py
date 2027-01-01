"""Read one scaled Umbriel toplevel frame for a QML thumbnail."""
import base64
import subprocess
import sys

try:
    scale = min(1.0, max(0.1, float(sys.argv[2]))) if len(sys.argv) > 2 else 0.25
    png = subprocess.check_output(["grim", "-s", f"{scale:.2f}", "-T", sys.argv[1], "-"],
                                  stderr=subprocess.DEVNULL, timeout=1.2)
except (OSError, ValueError, subprocess.SubprocessError):
    sys.exit(1)
if png.startswith(b"\x89PNG\r\n\x1a\n"):
    print("data:image/png;base64," + base64.b64encode(png).decode("ascii"))
