#!/usr/bin/env bash
# Bootstrap MephistoOS from GitHub, then install its user dotfiles.
set -euo pipefail

REPO_URL="https://github.com/0Faust/MephistoOS.git"
INSTALL_DIR="${MEPHISTO_INSTALL_DIR:-$HOME/MephistoOS}"

if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
    echo "Run this installer as your regular user, not as root." >&2
    exit 1
fi
command -v git >/dev/null 2>&1 || {
    echo "git is required. On Arch/CachyOS: sudo pacman -S --needed git" >&2
    exit 1
}

if [[ -d "$INSTALL_DIR/.git" ]]; then
    git -C "$INSTALL_DIR" pull --ff-only
elif [[ -e "$INSTALL_DIR" ]]; then
    echo "Install directory already exists and is not a Git checkout: $INSTALL_DIR" >&2
    echo "Move it aside or set MEPHISTO_INSTALL_DIR to another path." >&2
    exit 1
else
    git clone --depth 1 "$REPO_URL" "$INSTALL_DIR"
fi

exec bash "$INSTALL_DIR/install.sh" "$@"
