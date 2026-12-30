<div align="center">

# MephistoOS

**A Next-Generation Wayland Desktop Shell Built on [Umbriel](https://github.com/noctalia-dev/umbriel) and [Quickshell](https://quickshell.outfoxxed.me/) (Qt 6)**

*Read this in [Russian (Русский)](README.md)*

[![Release](https://img.shields.io/badge/release-v1.0.0-ff6a2b?style=for-the-badge)](https://github.com/0Faust/MephistoOS/releases/tag/v1.0.0)
[![Wayland](https://img.shields.io/badge/Wayland-Umbriel%20%E2%89%A5%201.1.0-1f2430?style=for-the-badge)](https://github.com/noctalia-dev/umbriel)
[![Quickshell](https://img.shields.io/badge/Quickshell-Qt%206.10%E2%80%936.12-2d333b?style=for-the-badge)](https://quickshell.outfoxxed.me/)
[![OS](https://img.shields.io/badge/Arch%20%7C%20CachyOS-1--Command%20Install-1793d1?style=for-the-badge)](#one-command-installation)
[![License](https://img.shields.io/badge/License-MIT%20%2F%20AGPL--3.0-d4a853?style=for-the-badge)](LICENSE)

<br/>

<img src="docs/screenshots/theme-classic.jpg" alt="MephistoOS Classic — Adaptive 32-bit Hi-Bit Studio" width="100%" />

</div>

---

## Overview

**MephistoOS** is a standalone, modular Wayland desktop environment for **Arch Linux / CachyOS** powered by **Umbriel** and **Quickshell**, engineered for **zero idle overhead**: heavy overlays load lazily (`LazyLoader`), animations and telemetry auto-pause in fullscreen games and battery eco mode, and all user state stays cleanly isolated under `~/.config/mephistoos`.

Selected features were reworked from [AngelOS-Dotfiles](https://github.com/0Faust/AngelOS-Dotfiles) and [MixaDoDs/AngelOS-Dotfiles](https://github.com/MixaDoDs/AngelOS-Dotfiles); authorship and licenses are documented in [CREDITS.md](CREDITS.md) and [THIRD-PARTY.md](THIRD-PARTY.md).

---

## 4 Signature Themes with Diegetic 1920×1080 Interactive Scenes

Each theme (**`classic`**, **`mephisto`**, **`relic`**, **`serp`**) ships its own taskbar, Halo, popups, Settings aesthetic, and **live interactive 1920×1080 diegetic scene** where the clock, weather, status/media/timer display, and `SYS.MON / NET.MON / AUD.MON` telemetry render **directly inside the physical screens of the artwork** with matched perspective:

<table>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/theme-classic.jpg" alt="Classic — 32-bit Studio" width="100%" /><br/>
      <b>Classic · 32-bit Studio</b> — adaptive Hi-Bit pixel studio room with live time-of-day, weather, focus blinds, retro CRT &amp; PVM telemetry, and a Hi-Fi VFD cassette Halo.
    </td>
    <td width="50%">
      <img src="docs/screenshots/theme-mephisto.jpg" alt="Mephisto — Obsidian & Lava" width="100%" /><br/>
      <b>Mephisto · Obsidian &amp; Lava</b> — volcanic obsidian sanctum with forged-iron monitors, rising embers, lava accents, and embedded telemetry.
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/theme-relic.jpg" alt="Relic — Cathedral Gold" width="100%" /><br/>
      <b>Relic · Cathedral Gold</b> — gothic astronomical observatory with suspended armillary sphere, candlelight, golden motes, and perspective-sheared brass <code>SYS.MON</code> tablet.
    </td>
    <td width="50%">
      <img src="docs/screenshots/theme-serp.jpg" alt="Serpantinum — Liquid Glass" width="100%" /><br/>
      <b>Serpantinum · Liquid Glass</b> — alpine glass penthouse with bonsai, moss terrarium, frameless translucent studio monitor, floating islands, and blur.
    </td>
  </tr>
</table>

### Control-Deck Setup Wizard & Native Theme Settings

<table>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/setup-wizard.jpg" alt="MephistoOS Control-Deck Setup Wizard" width="100%" /><br/>
      <b>First-Run Setup Wizard:</b> 8 cohesive sections with a clickable navigation rail, live 4-theme preview, workflow presets, package catalog, and native <b>GitHub CLI (<code>gh</code>)</b> QR-code settings sync.
    </td>
    <td width="50%">
      <img src="docs/screenshots/settings-serp.jpg" alt="Serpantinum Liquid Glass Settings" width="100%" /><br/>
      <b>Theme-Native Settings:</b> rounded Liquid Glass cards &amp; vector icons in Serpantinum, cathedral gold &amp; crimson in Relic, forged obsidian in Mephisto, and 32-bit studio frames in Classic.
    </td>
  </tr>
</table>

---

## Key Features in v1.0.0

- **Voxtype Voice Dictation (`Mod+Shift+V`):** offline Whisper on **Vulkan GPU** + **Silero VAD** + **`paste` output mode** (zero dropped characters) + 15-min idle auto-sleep (**−1.6 GB RAM**).
- **Screen OCR (`Mod+Shift+O`) & EN↔RU Translator (`Mod+Shift+Y` / `Mod+Alt+O`):** region OCR (`slurp` + `grim` + `tesseract rus+eng`), selection/clipboard translation, OCR+translate, and inline `tr <text>` in Launcher.
- **QR Generator & Screen Scanner (`Mod+Alt+Q`):** instant QR popup from clipboard or text (`qr <text>`) and screen QR decoding (`zbarimg`).
- **Lazy Quick Notes & Todo Drawer (`Mod+Alt+N`):** interactive checklist & Markdown scratchpad auto-saved to `~/.config/mephistoos/notes.md`.
- **Raycast/Vicinae-Style Launcher (`Mod+Space`):** `kill`, `ports`, `svc`, `vpn`, `qr`, `tr`, `remind`, `snap`, `;snippets`, `#hex` converter, `uuid`, `pass`, `ts`, `b64`.
- **1-Click VPN Manager & Per-App Audio Router:** NetworkManager WireGuard/OpenVPN toggles in the network popup, plus per-application PipeWire sink routing (`pw-metadata`) in the mixer.
- **System Health & Kernel `sched_ext` (`scxctl`):** live Top-5 RAM/CPU process killer, 1-click `BORE` / `scx_lavd` / `scx_bpfland` switching, and automatic AC ↔ battery `scx_lavd` mode sync.
- **Notifications 2.0, Live `btop`/`cava` Palette Sync, Visual Umbriel Window Rules Editor, DDC/CI External Monitor Brightness (`ddcutil`), and Stream Privacy (`Mod+Shift+X`).**

---

## One-Command Installation

For **Arch Linux** and **CachyOS** (installs Umbriel, Quickshell, `github-cli`, `qrencode`, `zbar`, `tesseract`, `networkmanager`, `bluez`, `fastfetch`, `nautilus`, `kitty`, `foot`, fonts, cursor, portals, and session files):

```bash
curl -fsSL https://raw.githubusercontent.com/0Faust/MephistoOS/main/install-one-command.sh | bash
```

Flags: `--help`, `--dry-run`, `--skip-packages`, `--install-dir DIR`, `--no-session`, `--enable-sddm`, `--import-angelos`.

---

## Architecture & Licenses

- **Single compositor IPC owner:** [`adapter/mephisto_adapter.py`](adapter/mephisto_adapter.py) (`control.sock` + `state.json`).
- **Transactional TOML writes:** [`adapter/toml_txn.py`](adapter/toml_txn.py) (`flock`, backup, `umbriel config validate -c`, atomic replace, auto-rollback timer).
- **Compatibility & Licenses:** tested on **Umbriel `>= 1.1.0`** and **Quickshell (Qt 6.10–6.12)**. Core repo: [MIT](LICENSE); `Serpantinum` module (`shell/modules/serp/`): **GNU AGPL-3.0** ([THIRD-PARTY.md](THIRD-PARTY.md)).
- **Docs:** [PARITY.md](PARITY.md) · [PROGRESS.md](PROGRESS.md) · [docs/PLUGINS.md](docs/PLUGINS.md) · [CREDITS.md](CREDITS.md)
