#!/usr/bin/env bash
# Bootstrap MephistoOS from GitHub, then install its user dotfiles.
set -euo pipefail

REPO_URL="https://github.com/0Faust/MephistoOS.git"
INSTALL_DIR="${MEPHISTO_INSTALL_DIR:-$HOME/MephistoOS}"
PACKAGES=(
    git python quickshell umbriel
    xdg-desktop-portal xdg-desktop-portal-umbriel xdg-desktop-portal-gtk
    pipewire wireplumber pipewire-pulse brightnessctl
    sddm foot kitty nautilus firefox
    grim slurp wl-clipboard wtype util-linux wf-recorder
    tesseract tesseract-data-eng tesseract-data-rus
)

if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
    echo "Run this installer as your regular user, not as root." >&2
    exit 1
fi
command -v pacman >/dev/null 2>&1 || {
    echo "This one-command installer currently supports Arch Linux and CachyOS (pacman)." >&2
    exit 1
}

if [[ ! -r /etc/arch-release ]] && ! grep -qE '^ID=(arch|cachyos)$|^ID_LIKE=.*arch' /etc/os-release 2>/dev/null; then
    echo "This installer supports Arch Linux and CachyOS only." >&2
    exit 1
fi

echo "==> Installing MephistoOS, audio, portal, and desktop packages with pacman..."
# Under `curl ... | bash`, stdin is the script itself: pacman's confirmation prompts
# would read (and swallow) lines of this script. Send them to the terminal instead.
if [[ -t 0 ]]; then
    sudo pacman -Syu --needed "${PACKAGES[@]}"
elif { : </dev/tty; } 2>/dev/null; then
    sudo pacman -Syu --needed "${PACKAGES[@]}" </dev/tty
else
    echo "pacman needs a terminal to ask for confirmation, but none is available." >&2
    echo "Download install-one-command.sh and run it from an interactive shell instead." >&2
    exit 1
fi

if [[ -d "$INSTALL_DIR/.git" ]]; then
    if [[ -n "$(git -C "$INSTALL_DIR" status --porcelain)" ]]; then
        echo "The checkout has local changes: $INSTALL_DIR" >&2
        echo "Commit or stash them, then run this command again." >&2
        exit 1
    fi
    git -C "$INSTALL_DIR" fetch origin main
    local_tree="$(git -C "$INSTALL_DIR" rev-parse 'HEAD^{tree}')"
    remote_tree="$(git -C "$INSTALL_DIR" rev-parse 'FETCH_HEAD^{tree}')"
    if [[ "$local_tree" != "$remote_tree" ]]; then
        if git -C "$INSTALL_DIR" merge-base --is-ancestor HEAD FETCH_HEAD; then
            git -C "$INSTALL_DIR" merge --ff-only FETCH_HEAD
        else
            echo "The checkout has diverged from GitHub main; leaving it untouched: $INSTALL_DIR" >&2
            exit 1
        fi
    fi
elif [[ -e "$INSTALL_DIR" ]]; then
    echo "Install directory already exists and is not a Git checkout: $INSTALL_DIR" >&2
    echo "Move it aside or set MEPHISTO_INSTALL_DIR to another path." >&2
    exit 1
else
    git clone --depth 1 "$REPO_URL" "$INSTALL_DIR"
fi

bash "$INSTALL_DIR/install.sh" "$@"

echo "==> Registering the MephistoOS Wayland session for SDDM..."
sudo install -d /usr/local/bin
sudo ln -sfn "$INSTALL_DIR/session/mephistoos-session.sh" /usr/local/bin/mephistoos-session
sudo install -Dm644 "$INSTALL_DIR/session/mephistoos.desktop" /usr/share/wayland-sessions/mephistoos.desktop

cat <<'EOF'

MephistoOS is installed. At the login screen, choose “MephistoOS (Umbriel)”.
SDDM was installed and the session registered; the current display manager was not enabled or replaced.
EOF
