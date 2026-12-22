#!/usr/bin/env bash
# Install or remove the MephistoOS pixel-gothic Plymouth boot splash theme.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
THEME_SRC="$SCRIPT_DIR/mephistoos"
THEME_DST="/usr/share/plymouth/themes/mephistoos"
DRY_RUN=0
UNINSTALL=0

for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY_RUN=1 ;;
        --uninstall) UNINSTALL=1 ;;
        -h|--help)
            echo "Usage: sudo $0 [--dry-run] [--uninstall]"
            exit 0
            ;;
        *)
            echo "Unknown option: $arg" >&2
            exit 2
            ;;
    esac
done

run() {
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] %s\n' "$*"
    else
        "$@"
    fi
}

if [[ "$DRY_RUN" -eq 0 && "$EUID" -ne 0 ]]; then
    echo "Please run as root: sudo $0 $*" >&2
    exit 1
fi

if [[ "$UNINSTALL" -eq 1 ]]; then
    run rm -rf "$THEME_DST"
    if command -v plymouth-set-default-theme >/dev/null 2>&1; then
        run plymouth-set-default-theme -R bgrt || true
    fi
    echo "MephistoOS Plymouth theme removed."
    exit 0
fi

if ! command -v plymouth-set-default-theme >/dev/null 2>&1; then
    echo "plymouth is not installed. Install it first: sudo pacman -S plymouth" >&2
    exit 1
fi

run mkdir -p "$THEME_DST"
run cp -R "$THEME_SRC/." "$THEME_DST/"
run plymouth-set-default-theme -R mephistoos
echo "MephistoOS Plymouth theme installed. Make sure 'plymouth' is in /etc/mkinitcpio.conf HOOKS and 'quiet splash' is in your bootloader."
