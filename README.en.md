# MephistoOS

*Read this in [Russian](README.md).*

MephistoOS is a standalone Wayland desktop environment built on [Umbriel](https://github.com/noctalia-dev/umbriel) and Quickshell. It reuses and reworks selected features from [AngelOS-Dotfiles](https://github.com/0Faust/AngelOS-Dotfiles) and its upstream [MixaDoDs/AngelOS-Dotfiles](https://github.com/MixaDoDs/AngelOS-Dotfiles); authorship and licenses are documented in [CREDITS.md](CREDITS.md) and [THIRD-PARTY.md](THIRD-PARTY.md).

Available themes: **`classic`**, **`relic`**, **`mephisto`**, and **`serp`** (Serpantinum). Legacy excluded themes (`Golden Gate`, `Desktop 10`, `Win10`, `Windose`, `Stream`, `Control Center`) have been removed; profiles referencing a removed skin automatically fall back to `classic`.

> **Compatibility & Licenses:** tested on **Umbriel `>= 1.1.0`** and **Quickshell (Qt 6.10–6.12)**. The core repository is licensed under [MIT](LICENSE), while the `Serpantinum` theme module (`shell/modules/serp/`) is licensed under **GNU AGPL-3.0** (see [THIRD-PARTY.md](THIRD-PARTY.md)).
>
> **`input` group security note:** adding your user to the `input` group (used for lone `Super`-key tap and Caps Lock LED) grants all processes running as your user read access to `/dev/input/event*`. Join it deliberately; without it, the shell still works via standard Umbriel keybindings.

## Architecture

- **Single compositor IPC owner:** [`adapter/mephisto_adapter.py`](adapter/mephisto_adapter.py) is the only process talking to Umbriel IPC. The shell and CLI communicate exclusively through its Unix socket (`control.sock`) and `state.json`.
- **Transactional TOML writes:** [`adapter/toml_txn.py`](adapter/toml_txn.py) uses `flock`, backups, `umbriel config validate -c`, atomic replacement, and an auto-rollback timer for monitor changes (`--confirm-timeout`).
- **Isolated from AngelOS:** MephistoOS stores settings in `~/.config/mephistoos` and logs in `~/.local/state/mephistoos/`, leaving `~/.config/angelos` and `niri` untouched.
- **Crash supervision:** `session/mephistoos-session.sh` supervises and auto-restarts both the adapter and Quickshell on unexpected crashes; optional systemd user units are also provided in `session/systemd/`.

## Installation & Launch

Umbriel is installed as a system package on Arch/CachyOS and resolved from `PATH` (local builds remain a development fallback).

One-command install on Arch/CachyOS (requires `sudo` for system packages and Wayland session registration):

```bash
curl -fsSL https://raw.githubusercontent.com/0Faust/MephistoOS/main/install-one-command.sh | bash
```

Installer flags: `--help`, `--dry-run`, `--skip-packages`, `--install-dir DIR`, `--no-session`, `--enable-sddm`, `--import-angelos`. Example for an already-prepared system:

```bash
bash install-one-command.sh --skip-packages --dry-run
```

Direct `./install.sh --dry-run` verifies dependencies and TOML config after system packages are installed. `./install.sh --uninstall` removes the installed CLI, MephistoOS fonts, `Mephisto-Pixel` cursor, and portal config without touching `~/.config/mephistoos` or `~/.config/angelos`.

`session/umbriel-desktop.toml` is the repository template. On first launch (and in `install.sh`) it is copied to `~/.config/mephistoos/umbriel-desktop.toml`; UI changes edit only the user copy. To reset to defaults, delete `~/.config/mephistoos/umbriel-desktop.toml`.

Nested test session (without leaving your current session):

```fish
fish ~/MephistoOS/session/run.fish
```

## Live Session Management (`mephisto`)

Run `mephisto help` for all subcommands and `mephisto status` for active shell path, privacy state, and adapter health.

- `mephisto restart` — restart Quickshell only (preserves open windows and Umbriel)
- `mephisto reload` — validate and reload Umbriel config + restart Quickshell
- `mephisto doctor` — diagnose shell, adapter, Umbriel version, services, and logs
- `mephisto backup [create|list|restore <archive>]` — full backup/restore of settings and shaders
- `mephisto privacy on|off|toggle|status` — screen-share privacy (`block_capture`)
- `mephisto log` — live tail of `~/.local/state/mephistoos/shell.log`

## Keybindings (Umbriel session, `Mod = Super`)

- `Super+Return` (`foot`), `Super+T` (`kitty`), `Super+E` (files), `Super+Space` (launcher), `Super+S` (settings)
- `Alt+Tab` / `Alt+Shift+Tab` (window switcher), `Super+Tab` / `F9` (workspace overview)
- `Print` / `Super+Shift+S` (region screenshot with OCR/annotation/editor), `Super+Shift+R` (region recording), `Super+V` (clipboard)
- `Super+Ctrl+W` (wallpapers), `Super+Ctrl+T` (switch skin), `Super+/` (keybindings cheat sheet), `Super+Shift+X` (privacy toggle)
- `Super+Ctrl+Shift+M` (cycle Umbriel layouts: `scrolling` / `dwindle` / `master` / `stacking`), `Super+\`` / `Super+Shift+\`` (`scratchpad`)
- `Super+Ctrl+Shift+R` (restart shell), **`Super+Shift+E`** (instant logout to SDDM)

## Performance Benchmark

```sh
python3 ~/MephistoOS/probes/mephisto_baseline.py --out ~/mephisto-bench --warmup 30 --duration 120
```

## Documentation & Licenses

- Parity matrix: [PARITY.md](PARITY.md)
- Progress log: [PROGRESS.md](PROGRESS.md)
- Plugins & Theme API: [docs/PLUGINS.md](docs/PLUGINS.md)
- Licenses & attribution: [LICENSE](LICENSE) · [CREDITS.md](CREDITS.md) · [THIRD-PARTY.md](THIRD-PARTY.md)
