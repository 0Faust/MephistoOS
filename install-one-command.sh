#!/usr/bin/env bash
# Bootstrap MephistoOS on Arch Linux and CachyOS.
set -euo pipefail

REPO_URL="https://github.com/0Faust/MephistoOS.git"
INSTALL_DIR="${MEPHISTO_INSTALL_DIR:-$HOME/MephistoOS}"
DRY_RUN=0
SKIP_PACKAGES=0
# The default keeps the current display manager: SDDM is only enabled with --enable-sddm.
INSTALL_ARGS=(--keep-display-manager)
# the same list as shell/data/shell-packages.json (base, starter and the ticked parts): this file is
# also run alone through curl, so it carries its own copy; shell/tests/test_shell_packages.py compares
PACKAGES=(git github-cli curl python python-pillow python-numpy python-evdev python-gobject python-cairo
    quickshell qt6-imageformats qt6-multimedia qt6-webengine gtk3 gtk4 gtk-layer-shell
    xdg-desktop-portal xdg-desktop-portal-umbriel xdg-desktop-portal-gtk pipewire wireplumber
    pipewire-pulse brightnessctl upower power-profiles-daemon networkmanager bluez bluez-utils
    fastfetch grim slurp wl-clipboard wtype util-linux iproute2 procps-ng wf-recorder ffmpeg
    libvips tesseract tesseract-data-eng tesseract-data-rus qrencode zbar flatpak polkit
    xdg-utils xdg-user-dirs fontconfig noto-fonts noto-fonts-cjk noto-fonts-emoji ttf-dejavu
    gsettings-desktop-schemas libnotify umbriel sddm foot kitty nautilus firefox playerctl cava
    yt-dlp translate-shell gpu-screen-recorder hunspell hunspell-en_us hunspell-ru smartmontools
    pacman-contrib libsecret)

usage() {
    cat <<'EOF'
MephistoOS one-command installer (Arch Linux / CachyOS)

Usage:
  install-one-command.sh [options]

Options:
  --help, -h         Show this help
  --dry-run          Show planned actions; do not install or change files
  --skip-packages    Skip pacman (dependencies must already be installed)
  --install-dir DIR  Choose the checkout directory (or set MEPHISTO_INSTALL_DIR)
  --no-session       Install user files without registering a system session
  --keep-display-manager  Keep the currently configured display manager
  --no-input-group   Do not offer the 'input' group (Alt+Tab, the Win key, gestures)

The default leaves the current display manager unchanged. Run as your regular user;
sudo is requested only for pacman and system session files.
EOF
}

while (($#)); do
    case "$1" in
        -h|--help) usage; exit 0 ;;
        --dry-run) DRY_RUN=1; INSTALL_ARGS+=(--dry-run) ;;
        --skip-packages) SKIP_PACKAGES=1 ;;
        --install-dir)
            (($# >= 2)) || { echo "--install-dir requires a directory" >&2; exit 2; }
            INSTALL_DIR="$2"; shift
            ;;
        --no-session|--no-input-group|--enable-sddm|--keep-display-manager) INSTALL_ARGS+=("$1") ;;
        *) echo "Unknown option: $1" >&2; usage >&2; exit 2 ;;
    esac
    shift
done

if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
    echo "Run this installer as your regular user, not as root." >&2
    exit 1
fi
if [[ ! -r /etc/arch-release ]] && ! grep -qE '^ID=(arch|cachyos)$|^ID_LIKE=.*arch' /etc/os-release 2>/dev/null; then
    echo "This installer supports Arch Linux and CachyOS only." >&2
    exit 1
fi

if [[ "$SKIP_PACKAGES" -eq 0 ]]; then
    command -v pacman >/dev/null 2>&1 || { echo "Required command missing: pacman" >&2; exit 1; }
    if [[ "$DRY_RUN" -eq 1 ]]; then
        printf '[dry-run] sudo pacman -Syu --needed'
        printf ' %q' "${PACKAGES[@]}"
        printf '\n'
    else
        echo "==> Installing desktop and runtime packages..."
        # curl | bash feeds the script on stdin; package prompts must use the terminal.
        if [[ -t 0 ]]; then
            sudo pacman -Syu --needed "${PACKAGES[@]}"
        elif { : </dev/tty; } 2>/dev/null; then
            # shellcheck disable=SC2024
            sudo pacman -Syu --needed "${PACKAGES[@]}" </dev/tty
        else
            echo "pacman needs an interactive terminal. Download this script and run it locally." >&2
            exit 1
        fi
    fi
fi

# a fresh system gets git with the packages above
if [[ "$DRY_RUN" -eq 0 ]] && ! command -v git >/dev/null 2>&1; then
    echo "Required command missing: git" >&2
    exit 1
fi
if [[ -d "$INSTALL_DIR/.git" ]]; then
    if [[ -n "$(git -C "$INSTALL_DIR" status --porcelain)" ]]; then
        echo "Checkout has local changes; leaving it untouched: $INSTALL_DIR" >&2
        exit 1
    fi
    if [[ "$DRY_RUN" -eq 1 ]]; then
        echo "[dry-run] git -C $(printf %q "$INSTALL_DIR") fetch origin main and fast-forward if possible"
    else
        git -C "$INSTALL_DIR" fetch origin main
        if ! git -C "$INSTALL_DIR" merge-base --is-ancestor HEAD FETCH_HEAD; then
            echo "Checkout diverges from GitHub main; leaving it untouched: $INSTALL_DIR" >&2
            exit 1
        fi
        git -C "$INSTALL_DIR" merge --ff-only FETCH_HEAD
    fi
elif [[ -e "$INSTALL_DIR" || -L "$INSTALL_DIR" ]]; then
    echo "Install directory exists and is not a Git checkout: $INSTALL_DIR" >&2
    echo "Move it aside or choose another directory with --install-dir." >&2
    exit 1
elif [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] git clone --depth 1 $REPO_URL $(printf %q "$INSTALL_DIR")"
else
    git clone --depth 1 "$REPO_URL" "$INSTALL_DIR"
fi

if [[ "$DRY_RUN" -eq 1 ]]; then
    echo "[dry-run] bash $INSTALL_DIR/install.sh ${INSTALL_ARGS[*]}"
    exit 0
fi

bash "$INSTALL_DIR/install.sh" "${INSTALL_ARGS[@]}"
