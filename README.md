# MephistoOS

MephistoOS — самостоятельный проект рабочего стола на базе [Umbriel](https://github.com/noctalia-dev/umbriel) и Quickshell. В нём повторно используются и переработаны отдельные функции из [AngelOS-Dotfiles](https://github.com/0Faust/AngelOS-Dotfiles) и их upstream [MixaDoDs/AngelOS-Dotfiles](https://github.com/MixaDoDs/AngelOS-Dotfiles); авторство и лицензии указаны в [CREDITS.md](CREDITS.md) и [THIRD-PARTY.md](THIRD-PARTY.md).

Утверждённые темы — **`classic`** и **`relic`** (1:1). Исключённые темы (`Golden Gate`, `Serp`, `Desktop 10`, `Win10`, `Windose`, `Stream`, `Control Center`) удалены; профиль с удалённым скином автоматически переходит на `classic`.

## Архитектура

- **Единый адаптер композитора:** [`adapter/mephisto_adapter.py`](adapter/mephisto_adapter.py) — единственный процесс, говорящий с IPC Umbriel. Оболочка и CLI общаются только через его Unix-сокет (`control.sock`) и `state.json`.
- **Транзакционное сохранение TOML:** [`adapter/toml_txn.py`](adapter/toml_txn.py) — `flock`, бэкап, проверка `umbriel config validate -c`, атомарная замена и таймер автоотката для мониторов (`--confirm-timeout`).
- **Изоляция от AngelOS:** настройки MephistoOS хранятся в `~/.config/mephistoos`, логи — в `~/.local/state/mephistoos/`, поэтому рабочий `~/.config/angelos` и `niri` не затрагиваются.

## Установка и запуск

Umbriel устанавливается как системный пакет Arch/CachyOS, а MephistoOS использует его из `PATH` (локальная сборка остаётся резервным вариантом для разработки). Установка Umbriel и его родного портала:

```sh
sudo pacman -Syu umbriel xdg-desktop-portal-umbriel
```

Пакет Umbriel подтягивает `wlroots0.20` и портал как зависимости; в текущих Arch/CachyOS репозиториях у пакета нет объявленных конфликтов. После установки оболочки и регистрации SDDM-сессии (команды ниже) выйдите из текущего сеанса и выберите **MephistoOS (Umbriel)**.

На Arch/CachyOS, когда Umbriel и `qs` уже установлены, оболочку и пользовательские dotfiles MephistoOS можно установить одной командой:

```bash
curl -fsSL https://raw.githubusercontent.com/0Faust/MephistoOS/main/install-one-command.sh | bash
```

Команда скачивает репозиторий в `~/MephistoOS` (или использует существующий checkout), обновляет его fast-forward и запускает `install.sh`. Для проверки без изменений сначала можно клонировать репозиторий и вызвать `./install.sh --dry-run`. Установщик требует `qs`, `python3` и установленный Umbriel; системные зависимости и регистрацию SDDM он не меняет автоматически.

Регистрация отдельной Wayland-сессии в SDDM (рядом с `niri.desktop`):

```sh
sudo ln -sf ~/MephistoOS/session/mephistoos-session.sh /usr/local/bin/mephistoos-session
sudo install -m 644 ~/MephistoOS/session/mephistoos.desktop /usr/share/wayland-sessions/mephistoos.desktop
```

Вложенная тестовая сессия (без выхода из текущего сеанса):

```fish
fish ~/MephistoOS/session/run.fish
```

## Управление живой сессией (`mephisto`)

- `mephisto restart` — перезапустить только Quickshell (окна и Umbriel сохраняются)
- `mephisto reload` — провалидировать и перечитать конфиг Umbriel + перезапустить Quickshell
- `mephisto privacy on|off|toggle|status` — приватность трансляции (`block_capture`)
- `mephisto log` — живой лог `~/.local/state/mephistoos/shell.log`

## Основные клавиши (сессия Umbriel, `Mod = Super`)

- `Super+Return` (`foot`), `Super+T` (`kitty`), `Super+E` (файлы), `Super+Space` (лаунчер), `Super+S` (настройки)
- `Alt+Tab` / `Alt+Shift+Tab` (переключатель окон), `Super+Tab` / `F9` (обзор столов)
- `Print` / `Super+Shift+S` (Circle-скриншот с OCR/выделением/редактором), `Super+Shift+R` (запись области), `Super+V` (буфер обмена)
- `Super+Ctrl+W` (обои), `Super+Ctrl+T` (смена скина), `Super+/` (шпаргалка клавиш), `Super+Shift+X` (приватность трансляции)
- `Super+Ctrl+Shift+M` (переключение раскладок Umbriel: `scrolling` / `dwindle` / `master` / `stacking`), `Super+\`` / `Super+Shift+\`` (`scratchpad`)
- `Super+Ctrl+Shift+R` (перезапуск оболочки), **`Super+Shift+E`** (мгновенный выход в SDDM)

## Замер производительности против AngelOS (`angelos2`)

```sh
python3 ~/MephistoOS/probes/mephisto_baseline.py --out ~/mephisto-bench --warmup 30 --duration 120
```

## Документация и лицензии

- Матрица паритета: [PARITY.md](PARITY.md)
- Журнал этапов: [PROGRESS.md](PROGRESS.md)
- Лицензия и атрибуции: [LICENSE](LICENSE) · [CREDITS.md](CREDITS.md) · [THIRD-PARTY.md](THIRD-PARTY.md)
