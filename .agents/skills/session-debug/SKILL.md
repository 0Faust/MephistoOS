---
name: session-debug
description: Диагностика запуска и падений сессии MephistoOS, Quickshell, адаптера и Umbriel.
---
1. Логи в `~/.local/state/mephistoos/`: `session.log`, `compositor.log`, `adapter.log`, `shell.log`.
2. Начни с `mephisto status` и конца логов. `mephisto log` следит за логом бесконечно, поэтому читай файл через `tail -n 100`.
3. Порядок запуска смотри в `session/mephistoos-session.sh`.
4. Следуй скиллу `systematic-debugging`: сначала причина, потом правка.
5. Не перезапускай композитор и сессию без согласия владельца.
