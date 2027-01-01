---
name: mephistoos
description: >-
  Правила работы с MephistoOS: границы адаптера Umbriel, транзакционный TOML,
  темы classic/relic, Plugin API, QML-синглтоны и обязательные проверки.
  Использовать при любых изменениях в репозитории MephistoOS.
whenToUse: >-
  Правка QML, Python-адаптера, TOML-конфигов, плагинов, тем, установщика или
  сессионных скриптов MephistoOS; разбор ошибок загрузки оболочки и проверка UI.
---

# MephistoOS

Этот скилл добавляет к общим правилам QML (`../qt-qml/SKILL.md`) контракты
самого репозитория. Общие правила Qt не отменяются, но при конфликте
побеждает существующий код и этот файл.

## Перед изменениями

1. Прочитай `.entire/agent-guide.md` — там workflow Entire Brain (`brain brief`,
   `brain recall`, `brain remember`) и правило «сначала исходники, потом правка».
2. Прочитай `README.md`, `.planning/.active_plan` и `PROGRESS.md` — активный
   этап и уже принятые решения важнее догадок.
3. Проверь `git status` и не смешивай свою правку с чужими незакоммиченными
   изменениями.
4. Для API Quickshell и Qt сначала смотри Context7:
   `/websites/quickshell`, `/websites/doc_qt_io_qt-6`; затем локальные
   исходники и `qmllint`.

## Архитектурные границы

- **Единственный владелец IPC Umbriel** — `adapter/mephisto_adapter.py`.
  Оболочка и CLI не вызывают IPC композитора напрямую: только Unix-сокет
  `control.sock` и снимок `state.json`.
- Действия проходят через белый список адаптера; ID окна сверяется со
  снимком. Числовые позиции рабочих областей приводятся к числу, иначе
  Umbriel трактует `"2"` как имя.
- **TOML меняется только через `adapter/toml_txn.py`**: `flock`, бэкап,
  `umbriel config validate -c`, атомарная замена, таймер автоотката для
  мониторов. Не пиши TOML «руками» и не перезапускай композитор без
  валидации.
- Пользовательские настройки — `~/.config/mephistoos`, логи —
  `~/.local/state/mephistoos`, шаблон — `session/umbriel-desktop.toml`.
  Живые `~/.config/angelos` и `~/.config/niri` не трогать.

## Темы и UI

- Единственный источник цветов, шрифтов и размеров — `qs.services.Skin` и
  `qs.config.Theme`. Никаких `"#ff00aa"`, имён шрифтов и `I18n.exe()` вручную.
- В компонентах плагинов явно выставляй `property string settingsSkin:
  Skin.settingsSkin`.
- Поддерживаются 5 тем: `classic`, `relic`, `mephisto`, `serp` и `mosaic`; `Theme.hell` /
  `Theme.realm` переключают heaven/hell. Виджет, который заявляет `realms:
  ["heaven", "hell"]`, обязан сам перерисовываться для ада.
- Любой `Image` — с `sourceSize`; иначе полноразмерная декодировка.
- Каждое топ-level окно (`PanelWindow`, `FloatingWindow`, `PopupWindow`)
  обязано иметь `RightClickGuard` — иначе правый клик в угол может уронить Qt.
- Полноэкранный оверлей обязан иметь `mask:` или строку `// takes input:`
  с причиной, почему он забирает ввод.
- Quickshell.Io-типы (`FileView`, `Process`, `SocketServer`, `IpcHandler`, …)
  требуют `import Quickshell.Io`; без него не загрузится вся оболочка.

## QML-ловушки этого репозитория

- **Синглтоны:** не паренти QML-элементы к синглтону; циклы ловит
  `shell/tests/qml-singleton-cycles.py` (сейчас 183 синглтона, 0 циклов).
- **Циклы создания:** `Component creation is recursing` уже ловили на
  `Weather`; не трогай синглтон из `Component.onCompleted`/`Binding` в момент
  его создания. В таких местах используй `Timer` или отложенную загрузку.
- **Binding loop:** проверяй `Binding`/`onXChanged`, которые пишут в свой же
  источник; для производных значений используй `readonly property`.
- **Ленивые оверлеи:** тяжёлые окна подключай через `Loader`/`overlaysReady`,
  не создавай их все на старте.
- **Задержки адаптера:** `BROADCAST_DELAY` важен для Alt+Tab; не увеличивай
  его без теста подряд идущих `Esc` → `F8`.
- **Шейдеры:** после правки `.frag` пересобирай `.qsb`; `extras/lens-live`
  должен побайтно совпадать с `shaders/lens.frag.qsb`.

## Плагины MephistoOS

- Встроенные — `shell/plugins/<id>/`, пользовательские —
  `~/.config/mephistoos/plugins/<id>/`. Пользовательский плагин с тем же `id`
  перекрывает встроенный; `core: true` только у встроенных.
- `manifest.json` обязателен: `id`, `name`, `version`, `themes`, `realms`.
  У нового плагина ровно `["classic", "relic"]`; `["classic"]`/`["relic"]`
  допустимы только для существующего.
- Точки интеграции — `main`, `barWidget`, `desktopWidget`, `sidebarWidget`,
  `menuComponent`, `launcher`, `settings`, `menu`. У виджета рабочего стола
  обязательны `implicitWidth`/`implicitHeight`.
- Плагин получает объект `plugin` (`id`, `dir`, `manifest`, `url`, `settings`,
  `get`, `set`, `achieve`, `progress`, `achieved`).
- Готовый шаблон — `shell/plugins/_template/`; создание — через
  `shell/scripts/plugin-create.py` / Настройки → Плагины → Новый плагин.
- Plugin Studio (`shell/scripts/plugin-studio.py`) проверяет темы, realms,
  хардкод цветов и запускает черновик в `classic`, `relic` и `classic + hell`.

## Обязательные проверки

Запускай по возрастанию; не заменяй поздние ранние.

```sh
# 1. QML компилируется целиком (нужен живой Wayland/quickshell)
bash shell/scripts/qml-check.sh shell

# 2. Циклы синглтонов
python3 shell/tests/qml-singleton-cycles.py shell

# 3. Оффлайн self-test: static checks + unittest + offscreen QML smoke
bash shell/scripts/test-ui.sh shell

# 4. Python-тесты адаптера/TOML/выводов
python3 -m unittest discover -s shell/tests -p 'test_*.py' -v

# 5. Только статические проверки (быстро)
bash shell/scripts/static-checks.sh shell
```

`qml-check.sh` возвращает `3`, когда сама оболочка компилируется, но
падает publish-проверка (тесты/static-checks) — это не «всё хорошо».

Для изменений в compositor/UI, которые нельзя проверить статически:

```sh
fish session/run.fish --headless --screenshot /tmp/mephisto-shots
fish session/run.fish --headless --stage3-check /tmp/mephisto-stage3-check
```

Вложенная сессия использует временные `HOME`/`XDG` и приватный D-Bus;
живую сессию и `~/.config/angelos` она не трогает. Физический ввод,
фокус Wayland, портал/PipeWire и реальную запись headless-прогон не
доказывает — это принимает пользователь вручную.

## Безопасность и откат

- Не перезапускай композитор принудительно. Сначала `umbriel config validate -c`,
  затем `mephisto reload`; `mephisto restart` перезапускает только Quickshell.
- Правки клавиш выхода/терминала (`Super+Shift+E`, `Super+Ctrl+Shift+R`)
  предупреждай отдельно.
- После TOML-правки проверь, что откат мониторов сработал, и не оставляй
  таймер висеть.
- `install.sh`/`install-one-command.sh` меняют систему: сначала `--dry-run`,
  `--skip-packages` и только потом реальный запуск.

## Полезные команды

```sh
mephisto status
mephisto restart
mephisto reload
mephisto privacy on|off|toggle|status
mephisto log
umbriel --help
umbriel config validate -c <config>
```

## Pre-commit

В репозитории включён `.git/hooks/pre-commit` → `shell/scripts/pre-commit.sh`:
QML-линтер `qt-qml-review` по staged-строкам, `ruff` (`E9,F63,F7,F82`) по
изменённым Python-файлам и `shellcheck` по изменённым shell-скриптам (кроме
`shellcheck-legacy.txt`). Обход только осознанно:

```sh
SKIP_MEPHISTO_PRECOMMIT=1 git commit ...
```

`qmllint` в хуке не запускается: без quickshell-обвязки он не разрешает
`qs.*`-импорты и даёт ложные ошибки. Компиляцию всего дерева проверяет
`qml-check.sh`, а не pre-commit.

## Ссылки

- `docs/PLUGINS.md` — Plugin API и Theme API.
- `PARITY.md` — матрица паритета и результаты замеров.
- `PROGRESS.md` — журнал этапов и принятые решения.
- `.planning/` — активный план и findings.
- `.agents/skills/qt-qml/SKILL.md` — общие правила QML.
- `.agents/skills/qt-qml-review/SKILL.md` — ревью QML и `qmllint`.
