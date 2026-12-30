<div align="center">

# MephistoOS

**Авторская Wayland-оболочка нового поколения на базе [Umbriel](https://github.com/noctalia-dev/umbriel) и [Quickshell](https://quickshell.outfoxxed.me/) (Qt 6)**

*Читать на [английском (English)](README.en.md)*

[![Release](https://img.shields.io/badge/release-v1.0.0-ff6a2b?style=for-the-badge)](https://github.com/0Faust/MephistoOS/releases/tag/v1.0.0)
[![Wayland](https://img.shields.io/badge/Wayland-Umbriel%20%E2%89%A5%201.1.0-1f2430?style=for-the-badge)](https://github.com/noctalia-dev/umbriel)
[![Quickshell](https://img.shields.io/badge/Quickshell-Qt%206.10%E2%80%936.12-2d333b?style=for-the-badge)](https://quickshell.outfoxxed.me/)
[![OS](https://img.shields.io/badge/Arch%20%7C%20CachyOS-1--Command%20Install-1793d1?style=for-the-badge)](#установка-одной-командой)
[![License](https://img.shields.io/badge/License-MIT%20%2F%20AGPL--3.0-d4a853?style=for-the-badge)](LICENSE)

<br/>

<img src="docs/screenshots/theme-classic.jpg" alt="MephistoOS Classic — Adaptive 32-bit Hi-Bit Studio" width="100%" />

</div>

---

## О проекте

**MephistoOS** — самостоятельная модульная графическая среда для **Arch Linux / CachyOS** на композиторе **Umbriel** и **Quickshell**, спроектированная вокруг принципа **0% нагрузки в простое**: тяжёлые окна загружаются лениво (`LazyLoader`), анимации и телеметрия автоматически замирают в полноэкранных играх и в режиме экономии, а вся архитектура изолирована от сторонних конфигов.

В проекте переосмыслены и переработаны отдельные идеи из [AngelOS-Dotfiles](https://github.com/0Faust/AngelOS-Dotfiles) и [MixaDoDs/AngelOS-Dotfiles](https://github.com/MixaDoDs/AngelOS-Dotfiles); авторство и лицензии зафиксированы в [CREDITS.md](CREDITS.md) и [THIRD-PARTY.md](THIRD-PARTY.md).

---

## 4 фирменные темы с диегетическими 1920×1080 сценами

Каждая из 4 тем (**`classic`**, **`mephisto`**, **`relic`**, **`serp`**) обладает собственным визуальным языком, панелью, Нимбом, попапами и **живой интерактивной 1920×1080 сценой**, где часы, погода, статус/медиа/таймер и телеметрия (`SYS.MON / NET.MON / AUD.MON`) встроены **прямо внутрь физических экранов сцены** с учётом перспективы и кликаются напрямую на рабочем столе:

<table>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/theme-classic.jpg" alt="Classic — 32-bit Studio" width="100%" /><br/>
      <b>Classic · 32-bit Studio</b> — адаптивная Hi-Bit пиксельная комната с живым временем суток, погодой, шторами фокуса, ретро-CRT, PVM-телеметрией и Hi-Fi кассетным VFD-нимбом.
    </td>
    <td width="50%">
      <img src="docs/screenshots/theme-mephisto.jpg" alt="Mephisto — Obsidian & Lava" width="100%" /><br/>
      <b>Mephisto · Obsidian &amp; Lava</b> — вулканический обсидиановый санктум с коваными мониторами, живыми поднимающимися искрами, лавовыми акцентами и встроенной телеметрией.
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/theme-relic.jpg" alt="Relic — Cathedral Gold" width="100%" /><br/>
      <b>Relic · Cathedral Gold</b> — готическая астрономическая обсерватория с армиллярной сферой, свечами, золотой пыльцой и наклонной латунной скрижалью <code>SYS.MON</code>.
    </td>
    <td width="50%">
      <img src="docs/screenshots/theme-serp.jpg" alt="Serpantinum — Liquid Glass" width="100%" /><br/>
      <b>Serpantinum · Liquid Glass</b> — альпийский стеклянный пентхаус с японским бонсаем, террариумом, безрамочным стеклянным монитором, плавающими островами и размытием.
    </td>
  </tr>
</table>

### Мастер первого запуска и Настройки

<table>
  <tr>
    <td width="50%">
      <img src="docs/screenshots/setup-wizard.jpg" alt="MephistoOS Control-Deck Setup Wizard" width="100%" /><br/>
      <b>Мастер первого запуска (Control-Deck):</b> 8 разделов с кликабельной левой навигацией, живым переключением всех 4 тем, пресетами программ, каталогом пакетов и встроенной синхронизацией через <b>GitHub CLI (<code>gh</code>)</b> по QR-коду.
    </td>
    <td width="50%">
      <img src="docs/screenshots/settings-serp.jpg" alt="Serpantinum Liquid Glass Settings" width="100%" /><br/>
      <b>Нативные Настройки в каждой теме:</b> в Serpantinum — скруглённые Liquid Glass карточки и векторные иконки, в Relic — готическое золото и кармин, в Mephisto — кованый обсидиан, в Classic — 32-bit студия.
    </td>
  </tr>
</table>

---

## Полный функционал v1.0.0

### Продуктивность и инструменты (0% CPU в простое)
- **Голосовой ввод Voxtype (`Mod+Shift+V`):** локальный офлайн Whisper на **Vulkan GPU** + **Silero VAD** + режим вставки **`paste`** (без потери кириллических букв) + умный авто-сон через 15 минут простоя (**−1.6 ГБ RAM**).
- **Мгновенный OCR экрана (`Mod+Shift+O`):** выделение области (`slurp` + `grim` + `tesseract rus+eng`) → чистый текст сразу в буфере обмена.
- **Встроенный переводчик EN↔RU (`Mod+Shift+Y` / `Mod+Alt+O`):** перевод выделенного текста/буфера, перевод области экрана через OCR или прямо в лаунчере (`tr <текст>` / `перевод <текст>`).
- **QR-генератор и сканер с экрана (`Mod+Alt+Q`):** генерация QR из буфера или текста (`qr <текст>` в лаунчере) для передачи на телефон и мгновенный скан QR с экрана (`zbarimg` → буфер).
- **Боковая шторка Заметок и Todo (`Mod+Alt+N`):** интерактивный чек-лист задач + Markdown-блокнот с автосохранением в `~/.config/mephistoos/notes.md` (`LazyLoader` — 0 МБ пока закрыта).
- **Локальные напоминания:** `напомни 18:30 созвон`, `напомни 20m снять чайник`, `напоминания` прямо из лаунчера (`~/.config/mephistoos/reminders.json`).
- **Снимки рабочих столов (`WorkspaceSnapshots`) и Сниппеты (`;`):** сохранение/восстановление раскладок окон (`snap`) и быстрая вставка шаблонов (`;add ключ текст`).

### Лаунчер в стиле Raycast / Vicinae (`Mod+Space`)
- Поиск приложений, настроек, файлов, окон, калькулятор, конвертер цветов (`#ff6a2b` → RGB / HSL).
- **Dev & System команды:** `kill <процесс>`, `ports` / `port 3000`, `svc <systemd-юнит>`, `vpn`, `qr`, `uuid`, `pass [длина]`, `ts [epoch]`, `b64 <строка>`, `tr <фраза>`, `напомни ...`.

### Система, сеть, звук и железо
- **VPN-менеджер в 1 клик:** управление профилями `NetworkManager` (WireGuard / OpenVPN / TUN) прямо из попапа сети и лаунчера (`vpn`).
- **Per-App Audio Router:** независимая громкость и переключение устройства вывода у каждого приложения прямо в микшере (`pw-metadata`) во всех 4 темах.
- **Здоровье системы, RAM и планировщик ядра `sched_ext` (`scxctl`):** статус Umbriel / Voxtype / PipeWire, Топ-5 процессов по RAM с кнопкой `Kill`, переключение `BORE` / `scx_lavd (Gaming / Powersave)` / `scx_bpfland` в 1 клик + авто-переключение `scx_lavd` при переходе **Сеть ↔ Батарея**.
- **Уведомления 2.0:** кнопка **«Тихо 1ч»** (временный мьют конкретного приложения) и групповой счётчик `×N`.
- **Визуальный редактор правил окон Umbriel:** настройка `[[window_rules]]` (рабочий стол, `floating`, `fullscreen`) с транзакционной записью и живым `config-reload`.
- **Живая синхронизация палитры (`ThemeExport`):** автоматическое обновление тем для `kitty`, `foot`, `alacritty`, `ghostty`, `GTK 3/4`, **`btop`** и **`cava`** (с живым `SIGUSR1`).
- **Внешние мониторы (DDC/CI):** поддержка аппаратной яркости через `ddcutil` общим ползунком и клавишами.
- **Приватность на стриме (`Mod+Shift+X`):** скрытие выбранных окон (Telegram, Discord, Bitwarden, браузер) в захвате экрана (`block_capture`), оставляя их видимыми для тебя.
- **Игровой режим и авто-пауза:** автоматическое отключение анимаций, шейдеров и `sysmon` в полноэкранных играх и в `Power.eco`.

---

## Установка одной командой

Поддерживаются **Arch Linux** и **CachyOS**. Скрипт проверяет окружение, устанавливает все системные и UI-зависимости (включая `umbriel`, `quickshell`, `github-cli`, `qrencode`, `zbar`, `tesseract`, `networkmanager`, `bluez`, `fastfetch`, `nautilus`, `kitty`, `foot`), клонирует репозиторий, ставит шрифты, курсор `Mephisto-Pixel`, порталы и регистрирует Wayland-сессию:

```bash
curl -fsSL https://raw.githubusercontent.com/0Faust/MephistoOS/main/install-one-command.sh | bash
```

По умолчанию текущий дисплейный менеджер не меняется. Чтобы включить SDDM на следующую загрузку, передайте `--enable-sddm`.

Параметры установщика: `--help`, `--dry-run`, `--skip-packages`, `--install-dir DIR`, `--no-session`, `--enable-sddm`, `--import-angelos`.

```bash
# Проверка без изменений в системе
bash install-one-command.sh --dry-run
./install.sh --dry-run

# Тестовый запуск во вложенной сессии
fish ~/MephistoOS/session/run.fish
```

---

## Основные горячие клавиши (`Mod = Super`)

| Комбинация | Действие |
|---|---|
| `Mod + Space` | Лаунчер (`apps`, `kill`, `ports`, `svc`, `vpn`, `qr`, `tr`, `напомни`, `#hex`, `;сниппеты`) |
| `Mod + S` | Настройки MephistoOS |
| `Mod + Return` / `Mod + T` | Терминал (`foot` / `kitty`) |
| `Mod + E` / `Mod + B` | Проводник (`Nautilus`) / Браузер по умолчанию |
| `Mod + Shift + V` | Голосовой ввод (Voxtype Vulkan GPU + умный авто-сон) |
| `Mod + Shift + O` | OCR — распознать текст с области экрана (`rus+eng` → буфер) |
| `Mod + Shift + Y` / `Mod + Alt + O` | Перевод EN↔RU выделенного текста / OCR + перевод области |
| `Mod + Alt + N` | Боковая шторка быстрых заметок и Todo (`notes.md`) |
| `Mod + Alt + Q` | Скан QR-кода с экрана в буфер обмена |
| `Mod + Shift + S` / `Mod + Shift + R` | Умный скриншот области / Запись видео области |
| `Mod + Shift + X` | Приватность на стриме (`block_capture`) |
| `Mod + V` / `Mod + Shift + C` | История буфера обмена / Пипетка цвета |
| `Mod + ~` / `Mod + Shift + ~` | Карман окон (`scratchpad`) |
| `Mod + Tab` / `Alt + Tab` | Обзор рабочих столов / Переключатель окон |
| `Mod + Ctrl + W` / `Mod + Ctrl + T` | Выбор обоев / Быстрая смена темы |
| `Mod + Ctrl + Shift + R` / `Mod + Shift + E` | Перезапуск оболочки / Выход в SDDM |

---

## Управление живой сессией (`mephisto`)

- `mephisto restart` — перезапустить только Quickshell (окна и Umbriel сохраняются)
- `mephisto reload` — провалидировать и перечитать конфиг Umbriel + перезапустить оболочку
- `mephisto doctor` — диагностика оболочки, адаптера, версии Umbriel, сервисов и логов
- `mephisto backup [create|list|restore <архив>]` — локальный бэкап и восстановление конфигов
- `mephisto ipc setup` — открыть мастер настройки повторно в любой момент
- `mephisto privacy on|off|toggle|status` — управление приватностью трансляции
- `mephisto log` — живой лог `~/.local/state/mephistoos/shell.log`

---

## Архитектура и безопасность

- **Единый адаптер композитора:** [`adapter/mephisto_adapter.py`](adapter/mephisto_adapter.py) — единственный владелец IPC Umbriel; оболочка и CLI общаются только через Unix-сокет `control.sock` и `state.json`.
- **Транзакционный TOML:** [`adapter/toml_txn.py`](adapter/toml_txn.py) — `flock`, бэкап, валидация `umbriel config validate -c`, атомарная замена и автооткат мониторов (`--confirm-timeout`).
- **Полная изоляция:** пользовательские данные в `~/.config/mephistoos`, логи в `~/.local/state/mephistoos/`, сторонние `~/.config/angelos` и `~/.config/niri` не затрагиваются.
- **Совместимость и лицензии:** проверено на **Umbriel `>= 1.1.0`** и **Quickshell (Qt 6.10–6.12)**. Ядро репозитория — [MIT](LICENSE); модуль темы `Serpantinum` (`shell/modules/serp/`) — **GNU AGPL-3.0** ([THIRD-PARTY.md](THIRD-PARTY.md)).
- **Группа `input`:** опциональна (нужна для одиночного нажатия `Super` и Caps Lock LED; даёт процессам пользователя доступ на чтение `/dev/input/event*`).

## Документация

- Матрица паритета: [PARITY.md](PARITY.md)
- Журнал этапов: [PROGRESS.md](PROGRESS.md)
- Плагины и Theme API: [docs/PLUGINS.md](docs/PLUGINS.md)
- Лицензии и благодарности: [LICENSE](LICENSE) · [CREDITS.md](CREDITS.md) · [THIRD-PARTY.md](THIRD-PARTY.md)
