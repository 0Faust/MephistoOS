# MephistoOS

*Читать на [английском (English)](README.en.md).*

MephistoOS — самостоятельный проект рабочего стола на базе [Umbriel](https://github.com/noctalia-dev/umbriel) и Quickshell. В нём повторно используются и переработаны отдельные функции из [AngelOS-Dotfiles](https://github.com/0Faust/AngelOS-Dotfiles) и их upstream [MixaDoDs/AngelOS-Dotfiles](https://github.com/MixaDoDs/AngelOS-Dotfiles); авторство и лицензии указаны в [CREDITS.md](CREDITS.md) и [THIRD-PARTY.md](THIRD-PARTY.md).

Доступные темы оформления: **`classic`**, **`relic`**, **`mephisto`** и **`serp`** (Serpantinum). Исключённые устаревшие темы (`Golden Gate`, `Desktop 10`, `Win10`, `Windose`, `Stream`, `Control Center`) удалены; профиль с удалённым скином автоматически переходит на `classic`.

> **Совместимость и лицензии:** проверено на **Umbriel `>= 1.1.0`** и **Quickshell (Qt 6.10–6.12)**. Основной код репозитория распространяется под [MIT](LICENSE), а модуль темы `Serpantinum` (`shell/modules/serp/`) — под **GNU AGPL-3.0** (подробности в [THIRD-PARTY.md](THIRD-PARTY.md)).
>
> **Безопасность группы `input`:** добавление пользователя в группу `input` (нужно для одиночного нажатия `Win` и Caps Lock LED) даёт всем процессам пользователя право чтения `/dev/input/event*`. Вступайте в неё осознанно; без неё оболочка продолжает работать через обычные хоткеи Umbriel.

## Архитектура

- **Единый адаптер композитора:** [`adapter/mephisto_adapter.py`](adapter/mephisto_adapter.py) — единственный процесс, говорящий с IPC Umbriel. Оболочка и CLI общаются только через его Unix-сокет (`control.sock`) и `state.json`.
- **Транзакционное сохранение TOML:** [`adapter/toml_txn.py`](adapter/toml_txn.py) — `flock`, бэкап, проверка `umbriel config validate -c`, атомарная замена и таймер автоотката для мониторов (`--confirm-timeout`).
- **Изоляция от AngelOS:** настройки MephistoOS хранятся в `~/.config/mephistoos`, логи — в `~/.local/state/mephistoos/`, поэтому рабочий `~/.config/angelos` и `niri` не затрагиваются.

## Установка и запуск

Umbriel устанавливается как системный пакет Arch/CachyOS, а MephistoOS использует его из `PATH` (локальная сборка остаётся резервным вариантом для разработки).

На Arch/CachyOS оболочка, пользовательские dotfiles и системные зависимости устанавливаются одной командой (понадобится `sudo` для пакетов и регистрации сессии):

```bash
curl -fsSL https://raw.githubusercontent.com/0Faust/MephistoOS/main/install-one-command.sh | bash
```

Установщик проверяет дистрибутив и права до изменений, затем выполняет `pacman -Syu` и ставит Umbriel, Quickshell, SDDM, порталы, аудио, терминалы, файловый менеджер, браузер, управление яркостью, OCR, Flatpak, шрифтовый стек и зависимости интерфейса установки. Далее он обновляет чистый git-клон безопасным fast-forward либо клонирует репозиторий, устанавливает пользовательские файлы, шрифты CozetteVector и MephistoOS, курсор Mephisto-Pixel, а также запасные обои, если в `~/Pictures/MephistoOS` ещё нет своих. Первый запуск откроет мастер настройки; выбранные приложения сохраняются в `~/.local/state/mephistoos/apps.json`. Текущий дисплейный менеджер остаётся включённым. Чтобы включить SDDM на следующую загрузку, укажите `--enable-sddm`.

Параметры установщика: `--help`, `--dry-run`, `--skip-packages`, `--install-dir DIR`, `--no-session`, `--enable-sddm`, `--import-angelos`. Например, для уже подготовленной системы:

```bash
bash install-one-command.sh --skip-packages --dry-run
```

Прямой `./install.sh --dry-run` проверяет зависимости и TOML-конфиг после установки системных пакетов.

`session/umbriel-desktop.toml` — шаблон конфига Umbriel в репозитории. При первом запуске (и в `install.sh`) он копируется в `~/.config/mephistoos/umbriel-desktop.toml`; настройки из интерфейса (мониторы, цвета, эффекты) меняют уже пользовательскую копию, а шаблон остаётся чистым. Чтобы сбросить настройки к шаблону, удалите `~/.config/mephistoos/umbriel-desktop.toml` (сессия создаст его заново).

Вложенная тестовая сессия (без выхода из текущего сеанса):

```fish
fish ~/MephistoOS/session/run.fish
```

## Управление живой сессией (`mephisto`)

Вызов `mephisto help` показывает команды, а `mephisto status` — активный путь оболочки, состояние приватности и IPC-адаптера.

- `mephisto restart` — перезапустить только Quickshell (окна и Umbriel сохраняются)
- `mephisto reload` — провалидировать и перечитать конфиг Umbriel + перезапустить Quickshell
- `mephisto doctor` — диагностика оболочки, адаптера, версии Umbriel, сервисов и логов
- `mephisto backup [create|list|restore <архив>]` — полный бэкап/восстановление настроек и шейдеров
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
- Плагины и Theme API: [docs/PLUGINS.md](docs/PLUGINS.md)
- Лицензия и атрибуции: [LICENSE](LICENSE) · [CREDITS.md](CREDITS.md) · [THIRD-PARTY.md](THIRD-PARTY.md)
