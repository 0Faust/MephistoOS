# Ход работ

Этап 0. Проверены вершины трёх удалённых веток и локальный main, исходники тем, выбранный upstream Umbriel, привязки AngelOS и манифесты внешних плагинов. В checks.log записаны результаты двух исходных статических тестов Relic. В nested.log записана неудачная попытка вложенного запуска прежней сборки.

Ожидается подтверждение classic и relic на локальной ревизии 1528dfb4, решение по двум функциям Golden Gate и согласование архитектуры. До живой проверки остаются открыты точность эффектов, поведение захвата, исходные измерения и эталонные скриншоты. Разработка, установка и изменения в рабочей сессии не начинались.

## Предварительная проверка перед переносом

Решения по темам, игре, Golden Gate и Control Center получены. На AngelOS 1528dfb4 поставлен локальный тег mephistoos-angelos-baseline. Проверены три актуальные вершины GitHub; шесть локальных коммитов отсутствуют в их истории. [Коммиты и список файлов](audit/unpublished.txt). Публикация требует отдельного подтверждения.

Оба исправления fix/* присутствуют по содержимому. Для novel/launcher сопоставлены защита пустого stdout и ранний возврат results. Для serp сопоставлены объединение флагов, таймер, настройка и оба отступа. Архивные патчи zoom-toggle и изменений курсора сохранены отдельно в audit/umbriel-patches. Проверка на временном индексе: read-tree ae24886b, последовательный git apply --cached, сравнение после первого патча с 8c24f1d7, после второго — с рабочим деревом. Оба сравнения чистые.

Среда не видит процессы графической сессии и запрещает соединение с Wayland/niri и создание сокета тестовой D-Bus. Для запуска на хосте подготовлены замерщик и четыре пробы. Конфиг принят валидатором 1.0.0 из старой сборки, синтаксис GLSL ES проверен с тестовой обёрткой. Локальные логи находятся в audit/preflight.log. Замеры, скриншоты, сравнение портального захвата и подтверждение визуального поведения предстоят. Основной перенос ожидает отдельного «ок».

## Чистая сборка и пробы

Зависимости сборки скачаны только из официальных источников в `~/mephisto-build-deps` (meson 1.6.0, nlohmann/json 3.12.0), контрольные суммы записаны в SHA256SUMS. Чистое дерево `$HOME/umbriel-ae24886b` на `ae24886b` собрано с `buildtype=debugoptimized`, тестами и harness выключенными; получен `build/umbriel`, версия `umbriel 1.0.0 (v1.0.0-45-gae24886b16f5)`. Старая сборка и корзина не изменялись.

Синтетический прогон четырёх проб на чистой сборке завершился с кодом 2: подтверждены кэш миниатюры и прямой снимок свёрнутого окна, сдвиг и возврат ScreenQuake, синтетический перенос с инерцией и скрытие окна от wf-recorder/grim. Прямой снимок защищённого окна по ID истёк за 3 с и учтён отдельным результатом. Прогон реальной мышью тоже дал код 2: окно перенесено с `308,425` до `783,319`, после отпускания сместилось ещё на 2 px по вертикали; горизонтальная скорость в момент отпускания была нулевой. Граница экрана, PipeWire/портал, Alt+Tab, остальные эффекты, игра, плагины и установщик не проверены. Подробности и ссылки на summary.json — в [PARITY.md](PARITY.md#результаты-на-чистой-сборке-ae24886b).

Первый прогон выявил дефект стенда: синтетические события метились после синхронных IPC-перемещений, из-за чего перед отпусканием возникала пауза ~200 мс и скорость обнулялась. Метки синтетического жеста переведены на собственное расписание; повторный прогон подтвердил ненулевую скорость. Инерция мышью остаётся открытой: подтверждён только сдвиг на 2 px по вертикали. Основной перенос по-прежнему ожидает «ок».

## Этап 1: адаптер, отдельная сессия и панель

Создан единственный владелец IPC Umbriel — `adapter/mephisto_adapter.py`. Он подписывается на окна, рабочие области, выходы и тему, пишет снимок в `state.json`, отдаёт его по Unix-сокету и переживает разрыв соединения повторной подпиской. Оболочка и `adapter/mephisto-ctl.py` не обращаются к IPC композитора напрямую; действия проходят через белый список, ID окна сверяется со снимком. Числовые позиции рабочих областей приводятся к числу, иначе Umbriel трактует `"2"` как имя.

`shell/shell.qml` рисует фон и нижнюю панель Quickshell: бренд, позиции 1–4, заголовок активного окна, часы, переключатель classic/relic и индикатор IPC. Для вложенного выхода `WL-1` в `session/umbriel.toml` задано `min_workspaces = 4`. Шрифт Jacquard 12 Hell и ассет damask перенесены с лицензией OFL 1.1.

`session/run.fish` поднимает отдельную сессию с временными HOME/XDG и D-Bus, чистым Umbriel `ae24886b`, адаптером и оболочкой. Клавиши: `Mod+Return` (Mod = Alt), `Mod+Q`, `Mod+1..4`, `Mod+Shift+1..4`, `Mod+Escape`. В `~/mephisto-session.ezcM8B` отрисованы обе темы и получены снимки; в `~/mephisto-session.eaD06D` окно foot открыто через адаптер, переключение области 3 и обратно, закрытие окна и смена темы подтверждены `state.json` и снимками. Физическое нажатие клавиш, автозапуск и SDDM не проверены. [Подробности и снимки](PARITY.md#этап-1-адаптер-отдельная-сессия-и-панель)

## Этап 1, продолжение: настоящая панель AngelOS на адаптере

Временная `shell/shell.qml` заменена переносом настоящего AngelOS QML: в `shell/` лежат оригинальные `config`, `services`, `modules`, `widgets`, `assets`, `data`, `novel`, `plugins`. Файл `shell/shell.qml` теперь поднимает только `Background` и `Bar` из оригинала, без временной панели.

`services/Niri.qml` переписан как фасад адаптера. Он сохраняет публичный API AngelOS (`workspaces`, `windows`, `focusWindow`, `focusWorkspace`, `moveWindowToWorkspace`, `layoutOf`, `titleOf` и сигналы), читает снимок `state.json` по `MEPHISTO_ADAPTER_SOCKET` и отправляет действия в адаптер. ID окон Umbriel — строки; фасад выдаёт им стабильные числовые псевдонимы и возвращает строку в действиях. Тема адаптера связана с `Config.settingsUi.skin`, поэтому `mephisto-ctl theme relic|classic` переключает настоящую панель.

Проверено на чистой сборке `ae24886b` во вложенной сессии: оболочка загрузилась без ошибок конфигурации, `Background` и настоящая панель `Bar` отрисованы, показаны области 1–4 из снимка адаптера. Сняты `/tmp/mephisto-shots3/classic.png` и `relic.png`; они отличаются, значит смена скина работает. Предупреждения: нет шейдеров `.qsb`, нет `story/`, `scripts/privacy-look.py` и ключей niri — это ещё не перенесённые части. Исключённые темы (macOS/Golden Gate, Serp, Control Center) пока физически лежат в `modules/` для загрузки импортов; их удаление и чистка ссылок — следующий шаг.

## Этап 1: сравнение с живым профилем

`session/copy_config.py` копирует живой профиль AngelOS в временный HOME только для чтения источника: `settings.json` (без `plugins.data` и без токенов), `save.json`, `plugins/`, `~/.local/state/angelos` (без `backups`) и `~/.local/share/fonts`. Файлы с токенами пропускаются. `bar.autoHide` в копии выключен, чтобы панель попала в снимок.

`session/run.fish --headless --screenshot DIR` поднимает Umbriel с backend `headless` и выходом `HEADLESS-1` 1920x1080. Проверено: снимки ровно 1920x1080. `session/umbriel.toml` задаёт режим для `WL-1` и `HEADLESS-1`.

Активный профиль: скин `classic`, `appearance.mode=dark`, `px=2`, обои `wallpaper.live`, виджеты рабочего стола включены, `island.enabled=true`, шрифт Pixeloid Sans. На снимке совпали обои, часы `clock.exe`, `system.exe`, `disks.exe`, `music.exe`, `picture.exe`, панель с «пуск» и пиксельный шрифт. Не совпали: нет верхнего островка, нет строки погоды в `clock.exe` (сервис Weather не отдаёт `deg/icon/words`), нет уведомления о версии Qt, часть правых значков-плагинов (`cat`, `speedtest`, `codex-companion`) не установлена в `plugins/`. Quickshell собран под Qt 6.12.0, в системе 6.12.1: оболочка запустилась и отрисовалась, падений не было; систему не обновлял.

## Этап 1: исправления после сравнения

- Шрифт: причина была в `XDG_DATA_HOME`. fontconfig читает пользовательские шрифты из `$XDG_DATA_HOME/fonts`, а сессия задаёт свой `XDG_DATA_HOME`. Копия шрифтов теперь кладётся ещё и туда, затем `fc-cache`. Часы и тексты виджетов стали пиксельными (Pixeloid/Cozette).
- Погода: синглтон `Weather` не создавался из-за цикла при старте (`Component creation is recursing`). Он переименован в `Forecast`, а `Binding { target: ... }` в `DesktopWidgets.qml` заменён на `Timer`, чтобы не трогать синглтон во время создания. Ошибки `deg/icon/words` ушли, погода показывается.
- Мониторинг: скопированы `scripts/`, `story/`, `shaders/`, `bin/`; `sysmon.exe` показывает CPU, GPU, RAM, VRAM и три процесса. Intel GPU пуст: пакет `intel-gpu-tools` в системе не установлен.
- Раскладка: адаптер опрашивает `keyboard-layouts`; у вложенного выхода нет клавиатуры, поэтому для сессии заданы `MEPHISTO_KEYBOARD_LAYOUTS=ru,us`. В панели виден `RU`.
- Островок: добавлен `HaloHost`; в копии настроек `halo.screens=[]`, чтобы показывать его на `WL-1`/`HEADLESS-1`.
- Плагины: `run.fish` докладывает встроенные `shell/plugins` (включая `cat`, `speedtest`, `codex-companion`) в копию профиля, не перезаписывая пользовательские.
- Сборка: системный пакет `wlroots0.20` удалён в 15:31. Для запуска скачаны официальные пакеты `wlroots0.20`, `tomlplusplus`, `libliftoff` и распакованы в `~/mephisto-build-deps/wlroots020`; `LD_LIBRARY_PATH` задаётся только для Umbriel. Система не менялась.

## Этап 1: меню «Пуск»

- Причина: `shell.qml` не создавал `StartOverlay`. Кнопка «пуск» вызывала `Shell.toggleStart`, состояние менялось, но окна меню не было. Теперь `StartOverlay` и `Ipc` подключены в `shell.qml`.
- Проверено реальным вводом во вложенной сессии (headless, `wayland-0`):
  - клик по кнопке «пуск» открывает меню;
  - клик мимо меню закрывает его;
  - Esc закрывает меню;
  - клик по строке рекомендации запускает приложение (открылось окно `qt6ct`);
  - поиск + Enter запускает `foot` (число процессов выросло).
- Снимки: `screenshots/stage1-compare/start-classic.png`, `start-relic.png`.
- Осталось предупреждение `Binding loop detected for property relicInset` в `StartWin11.qml` (только в relic). Отрисовке не мешает.

## Приёмка этапа 2

13 декабря 2026 года пользователь сообщил: «Ручная проверка этапа 2 пройдена». Этап принят во вложенной сессии.

В сохранённом графическом прогоне Freebuff журнал оболочки зарегистрировал блокировку reboot, suspend, lock и care. Кадры того прогона лежат в screenshots/stage2. В текущей проверке вызваны обработчики QML в JS-контексте без системных API, включая poweroff, logout, прямой вызов Power.sleep, три входа «Обслуживания» и действия с монитором. Все 12 проверок дошли до заглушки. Блокировка показывает предпросмотр.

Вложенная сессия теперь использует копию профиля как XDG_CONFIG_HOME, убирает унаследованный NIRI_SOCKET и отключает доступ к системной шине через её адрес. Foot принял конфигурацию из временной копии, файлы палитры Foot и Kitty побайтно совпали с исходными. Список настроенных сочетаний Umbriel находится в session/umbriel.toml. Перенесены в том числе четыре пользовательских запуска из активного pixel-профиля. Вложенный Mod — Alt. Основной монитор защищён от запуска niri/SDDM-хелперов, а смена фокуса окна больше не сбрасывает черновик настроек экрана. Для меню Win11 устранена зависимость толщины рамки от вычисляемой высоты. Остальные PxBox сохранили прежнее правило.

Umbriel принял TOML, fish и парсер QML приняли изменённые файлы. Повторный запуск у Codex остановился при создании сокета D-Bus. Графическую проверку итоговой версии выполнил пользователь вручную.

В ручной чек-лист входили настройки и мониторы вложенной сессии, Alt+Enter и Alt+KP_Enter, Alt+T, Alt+S и четыре пользовательских запуска, клики по часам, звуку, колоколу и трею, уведомления, OSD и предпросмотр блокировки. Для classic и relic проверялись оформление терминала и рамки окон. Сохранённые снимки сделаны Freebuff до итоговой ручной приёмки. [Мониторы](https://github.com/0Faust/MephistoOS/blob/v1.0.0/screenshots/stage2/monitors.png) · [Клавиши](https://github.com/0Faust/MephistoOS/blob/v1.0.0/screenshots/stage2/shortcuts.png) · [Предпросмотр блокировки](https://github.com/0Faust/MephistoOS/blob/v1.0.0/screenshots/stage2/lock-preview.png) · [Заглушка перезагрузки](https://github.com/0Faust/MephistoOS/blob/v1.0.0/screenshots/stage2/reboot-blocked.png)

## Этап 3 · переключение окон и обзор рабочих столов

Профиль AngelOS выбирает стиль `angelos`, область `all`, подписи и задержку 150 мс. Во вложенной сессии AltTabHost показывает исходный AltTabAngel в цветах classic или relic. Клавиши Alt+Tab и Alt+Shift+Tab назначены также в основном niri. Доставка физического сочетания во вложенное окно — **не проверено**. Для отдельной проверки добавлены F8 и Shift+F8, выбор по Enter, отмена по Esc. F9 открывает обзор и позволяет перетащить окно на карточку рабочего стола.

Проверены валидатор Umbriel с правилами захвата, синтаксис fish, Python и QML, а на модельных данных — выбор по истории фокуса для трёх окон, обратный ход, отмена и проверка ID перед переносом. Для панели и обзора один компонент запрашивает кадр конкретного toplevel раз в секунду. Для приложения из списка приватности он оставляет значок, скрывает заголовок и пропускает запрос кадров даже до начала записи. Список из профиля учитывается при создании вложенной сессии. Для тех же app ID добавляются правила Umbriel block_capture. В переключателе профиля изначально используются значки приложений.

Ограничение Umbriel ae24886b — штатное сворачивание поддерживает плавающие окна. Для ручной проверки плиточное окно можно сделать плавающим по Alt+Shift+Space. Фокус по ID должен восстановить выбранное свёрнутое окно. В старых графических пробах был получен кадр свёрнутого окна со статическим маркером. Обновление меняющегося содержимого, защита миниатюр в реальной записи, ввод и перетаскивание на новой версии — **не проверено**. Среда запретила создание сокета D-Bus и подключение к Wayland/IPC. Новые снимки пока отсутствуют.

Из графического терминала для ручной проверки запустить `fish ~/MephistoOS/session/run.fish`. Для воспроизводимого прогона со снимками в новом каталоге:

```sh
fish ~/MephistoOS/session/run.fish --headless --stage3-check ~/mephisto-stage3-check
```

Прогон создаёт три тестовых окна. Проверяет переключение и отмену, перенос выбранного окна с фокусом, запрашивает кадры после смены цвета свёрнутого окна и проверяет цвет после восстановления. В каждой теме записывает верхнюю полосу обзора в составе видео вложенного экрана и проверяет её во всех декодированных кадрах. Окна с маркерами остаются на другом столе. Появление публичного маркера в миниатюре обязательно для положительного результата. Статусы записываются в summary.json, рядом сохраняются фактические снимки и видеозаписи. Доставку клавиш основным niri и перенос мышью нужно подтвердить во вложенном окне.

### Повторная проверка ввода

Первый пользовательский прогон дошёл до снимка switcher-classic.png. После него тест послал Esc. Строка 217 повторяла Esc уже при очистке после ошибки и прерывала весь прогон. В журнале headless-сессии 3eKxd4 зарегистрированы открытие слоя angelos-alttab и предупреждения Qt о wl_keyboard.leave. Старый стенд создавал отдельную виртуальную клавиатуру wtype для каждого нажатия и проверял только отображение слоя. Доставку конкретного Esc обработчику QML этот прогон не фиксировал.

Теперь тест держит одну Wayland-клавиатуру на протяжении сценария, ждёт клавиатурного фокуса слоя и проверяет подтверждение от обработчика Esc, Enter или отпускания Alt для текущего открытия. Затем отдельно проверяет закрытие слоя и возврат фокуса. Classic и relic проверяются независимо. Ошибки настройки, восстановления или самого сценария записываются в summary.json с названием шага. Проверка с искусственно потерянным Esc дала семь результатов, включая успешный последующий тест переноса. Доставка трёх событий в обработчик Qt проверена вне Wayland.

## Приёмка этапа 3

13 декабря 2026 года пользователь принял этап 3: повторный прогон `stage3-check-r3` прошёл полностью, а выбор окна кликом по карточке переключателя проверен пользователем вручную.

В прогоне `r2` `alt_release_nested`, `move_selected_window`, `minimized` и обе проверки записи прошли, но `switcher_classic` и `switcher_relic` упали на шаге «Enter: фокус перешёл ко второму окну». Разбор журналов (`~/mephisto-session.206EYn/{compositor,adapter}.log`) показал причину: пока открыт эксклюзивный слой `angelos-alttab`, Umbriel снимает фокус с окна (`Niri.focusedWindowId = -1`); после `Esc` следующий `F8` приходил через 19–22 мс — раньше `BROADCAST_DELAY = 0.05` адаптера, из-за чего `AltTab.step()` видел `focused === -1`, выбирал индекс `0` (текущее окно `private`) и по `Enter` отправлял `window-focus` для `private`.

Исправление: в `shell/services/AltTab.qml` добавлено отслеживание фокуса до открытия эксклюзивного слоя (`_preOpenFocusId`) и ожидаемого фокуса после `cancel()` / `commit()` (`_expectedFocusId`, окно 500 мс, сброс по реальному `Niri.focusedWindowId >= 0`), плюс немедленное обновление MRU при `commit()`. В `shell/modules/alttab/AltTabAngel.qml` клик по карточке фиксирует `inputReceipt = "<serial>:click"`. В `adapter/mephisto_adapter.py` `BROADCAST_DELAY` уменьшен до `0.01` с и добавлен ID окна в лог `action window-focus`.

Итог `~/mephisto-stage3-check-r3/summary.json`:
- `switcher_classic`: `passed`
- `switcher_relic`: `passed`
- `alt_release_nested`: `passed`
- `move_selected_window`: `passed`
- `minimized`: `live` (`second_colour_pixels: [42987, 42987, 42987]`)
- `recording_classic`: 63 кадра, `public_max: 704`, `private_max: 0`
- `recording_relic`: 67 кадров, `public_max: 703`, `private_max: 0`

Снимки сохранены в `screenshots/stage3/` ([switcher-classic](https://github.com/0Faust/MephistoOS/blob/v1.0.0/screenshots/stage3/switcher-classic.png), [switcher-relic](https://github.com/0Faust/MephistoOS/blob/v1.0.0/screenshots/stage3/switcher-relic.png), [overview-classic](https://github.com/0Faust/MephistoOS/blob/v1.0.0/screenshots/stage3/overview-classic.png), [overview-relic](https://github.com/0Faust/MephistoOS/blob/v1.0.0/screenshots/stage3/overview-relic.png), [minimized-before](https://github.com/0Faust/MephistoOS/blob/v1.0.0/screenshots/stage3/minimized-before.png), [minimized-after](https://github.com/0Faust/MephistoOS/blob/v1.0.0/screenshots/stage3/minimized-after.png)). На момент приёмки этапа 3 приватность через PipeWire и портал оставалась **не проверено**; позже проверена вручную (см. раздел «Измерения и лицензии» в `PARITY.md`).

## Этап 4 · чистка тем, живая сессия Umbriel и перенос функций

- **Фаза 4B (`001c3c9`, `2c2630f`):** удалены исключённые темы (`Golden Gate / mac`, `Serp`, `Desktop 10`, `Win10`, `Windose`, `Stream`, `AltTabNgo`, `AltTabY2k`, `StartTiles`, `plugins/skin-morph`; −47 690 строк), добавлен переход на `classic` для профилей с удалённым стилем, исправлена ошибка `ReferenceError: d10 is not defined` в `SettingsTree.qml` и вычищены 32 оставшихся обращения к удалённым `Theme.*`. Добавлена автопроверка разделов настроек `probes/stage4b.py`.
- **Живая Wayland-сессия Umbriel (`40a4a7a`, `62029bd`):** добавлены `session/umbriel-desktop.toml`, `session/mephistoos-session.sh`, `session/mephistoos.desktop` и CLI `shell/bin/mephisto` (`restart`, `reload`, `reload-umbriel`, `privacy`, `log`). Настройки MephistoOS изолированы в `~/.config/mephistoos`. Пользователь вошёл в живую сессию `MephistoOS (Umbriel)`.
- **Фаза 4C и утилиты (`80ff8e9`, `30c77f6`, `c17f814`, `1badab6`, `2aefc15`, `715222e`):**
  - Подключены и проверены в живой сессии: родной Circle-оверлей скриншотов (OCR/выделение/редактор/превью), классическая скриншотелка с верёвками (`mephisto-screenshot-region.py`), запись области (`mephisto-record-region.sh`, `mephisto-record-overlay.py`) и OCR (`mephisto-ocr-region.py`).
  - Исправлено скрытие браузера при обычных скриншотах (`preview_policy.py --when-enabled`: `block_capture` включается только при явном `mephisto privacy on` / `Super+Shift+X`).
  - Перенесён полный профиль горячих клавиш AngelOS (`keybinds-common.kdl` + `keybinds-pixel.kdl`), раскладки Umbriel (`scrolling`/`dwindle`/`master`/`stacking`), `scratchpad`, `fullscreen`/`maximize`/`floating`.
  - Подключены остальные оверлеи с отложенной загрузкой (`overlaysReady` 600 мс, без рекурсии `Theme`): `Launcher`, `ClipboardPicker`, `SidebarHost`, `KeySheetWindow`, `WallPickerWindow`, `SkinPickerWindow`, `LensOverlay`, `LensWindow`, `ChalkOverlay`, `QuickLookWindow`, `ConvertRing`, `ThemeStudioWindow`, `KeyCastOverlay`, `PolkitDialog`.
  - Добавлены транзакционный редактор TOML (`adapter/toml_txn.py` с валидацией `umbriel config validate -c` и таймером отката мониторов), безопасный установщик `install.sh`, замерщик `probes/mephisto_baseline.py`, `README.md`, `LICENSE`, `CREDITS.md` и `THIRD-PARTY.md`.
- **Быстрый замер живой сессии MephistoOS (`mephisto-bench-quick`, 5 с прогрев / 30,2 с, 29 отсчётов):** медиана PSS **602 970 KiB (588,8 MiB, −48,7% к `angelos2`)** — `umbriel` 64,6 MiB, `adapter` 15,4 MiB, `quickshell` 508,9 MiB; CPU в простое **1,49% ядра (−4,62 п.п. к `angelos2`)**.
- **Решено:** встроенная игра AngelOS, награды и дневник намеренно исключены из MephistoOS (подробности в `.planning/2026-12-18-mephistoos-full-parity-audit/findings.md`).
- **Проверено вручную:** приватность через PipeWire и портал работает (`mephisto privacy on/off`, `MephistoOS-portals.conf`; см. `PARITY.md`).
- **Полный 300-секундный замер на хосте (`mephisto-bench-300`, 30 с прогрев / 300,3 с, 295 отсчётов, активные окна Firefox/YouTube + Antigravity + kitty):**
  - PSS медиана: **670 916 KiB (655,2 MiB, −42,9% к `angelos2`)** — `umbriel` 97,3 MiB, `adapter` 15,7 MiB, `quickshell` 543,1 MiB.
  - CPU: **9,78% ядра** (`+3,67 п.п.` к `angelos2`), из них `umbriel` **8,23%**, `quickshell` **1,46%**, `adapter` **0,10%** (не чистый простой: композитинг активных окон/видео при `Direct scanout: inactive`).
- **HDR/VRR на физическом выходе `eDP-1` (`Chimei Innolux 0x1521`, 1920×1080 @ 144,003 Hz, 8-bit):**
  - `umbriel color`: `HDR mode on, requested yes, active no`, безопасный fallback в SDR `XR24` (`gamma22`, `203 cd/m2`), причина: **`display does not advertise PQ`** (матрица не заявляет HDR в EDID).
  - Поддержка `mpv` (плавность кадров) и HDR/VRR на внешнем совместимом мониторе — **не проверено**.
- **Поддержка и чистота репо (`f57f284`, `76e2483`):** полировка 144 Hz spring + фикс `updateSpring()` в `HaloWindow.qml`, удаление orphan-страниц `Achievements.qml` / `Stars.qml`, добавление `shell/tests/qml-singleton-cycles.py` и развязка циклов `Laptop <-> Power` и `Audio <-> MonoAudio` (**0 циклов среди 181 синглтона**, подключено в CI), полная очистка `shellcheck-legacy.txt`.
- **Serpantinum, снижение Idle CPU, чистка Python и Entire (`32d67cf`, `186d7c1`, `6265f42`, `c49505d`, `5ff4488`):**
  - Портирована тема Serpantinum и liquid-glass Halo, подключены все системные поверхности под `Serp.on` (включая `SerpDialogSession`/`Polkit`/`Idle`, `SerpSidebarPanel` в `SidebarHost.qml` и `SerpShotFrame` в `ShotEditor.qml`), добавлена проверка группы `input`, убран варнинг `angel-ear`.
  - Снижена фоновая нагрузка: backoff-сон (10–30 с при `noperm`/отсутствии устройств) в `shell/scripts/meta-tap.py`, добавлен `PR_SET_PDEATHSIG` в `shell/scripts/gesture-watch.py` (устранены зомби-копии после `mephisto restart`).
  - Применены 183 безопасных автофикса `ruff` в 98 Python-файлах; проверки `qml-check.sh` (832 файла, 0 ошибок), `qml-singleton-cycles.py` (0 циклов, 183 синглтона) и `test-ui.sh` (42/42) зелёные.
  - Включены чекпоинты Entire (`git-refs`) и агентские хуки (`.entire/settings.json`, `.agents/hooks.json`).
