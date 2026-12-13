# MephistoOS

Перенос оболочки AngelOS `1528dfb4` на Umbriel `ae24886b`. Утверждены темы classic и relic; Golden Gate и Control Center исключены.

## Этап 1

Запуск отдельной сессии во вложенном окне текущего Wayland-сеанса:

```fish
cd ~/MephistoOS
fish session/run.fish
```

Чистый Umbriel ожидается в `~/umbriel-ae24886b/build/umbriel`; другой путь задаётся через `MEPHISTO_UMBRIEL`. Скрипт создаёт временные HOME/XDG и D-Bus, не трогает рабочий AngelOS и niri. Временный каталог `~/mephisto-session.XXXXXX` остаётся для логов.

Клавиши: `Mod+Return` (Mod = Alt) — foot, `Mod+Q` — закрыть окно, `Mod+1..4` — рабочая область, `Mod+Shift+1..4` — перенести окно, `Mod+Escape` — подтверждение выхода.

Снимки обеих тем и сравнение с AngelOS:

```fish
fish session/run.fish --screenshot screenshots/stage1
```

Архитектура и статусы: [PARITY.md](PARITY.md). Ход работ: [PROGRESS.md](PROGRESS.md). Пробы Umbriel: [probes/README.md](probes/README.md).
