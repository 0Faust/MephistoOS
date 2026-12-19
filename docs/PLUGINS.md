# Плагины MephistoOS

Плагин — папка с `manifest.json` и QML-файлами. MephistoOS читает плагины из двух мест:

| Где | Что | Как удаляется |
| --- | --- | --- |
| `shell/plugins/<id>/` | встроенные плагины и `_template` | только скрывается (`Config.plugins.removed`), файлы остаются |
| `~/.config/mephistoos/plugins/<id>/` | пользовательские плагины | переезжает в `~/.local/state/mephistoos/plugin-trash/<stamp>-<id>/` |

Пользовательский плагин с тем же `id` перекрывает встроенный. Плагин с `"core": true` (только
встроенный) всегда включён и не удаляется. Папка `_template` в списке не показывается.

Новый плагин из шаблона: **Настройки → Плагины → Новый плагин** (запускает
`shell/scripts/plugin-create.py` и копирует `shell/plugins/_template/`). Готовые примеры —
`shell/plugins/*/manifest.json`.

## manifest.json

```json
{
  "id": "my-plugin",
  "name": "Мой плагин",
  "version": "0.1.0",
  "author": "",
  "description": "Что делает плагин",
  "icon": "heart",
  "enabledByDefault": false,
  "themes": ["classic", "relic"],
  "realms": ["heaven", "hell"],
  "menu": [{ "label": "Привет", "icon": "heart", "exec": "notify-send MephistoOS 'привет'" }],
  "barWidget": "BarWidget.qml",
  "desktopTitle": "my-plugin",
  "desktopWidget": "DesktopWidget.qml",
  "sidebarWidget": "SidebarBlock.qml",
  "menuComponent": "Menu.qml",
  "launcher": "Launcher.qml",
  "main": "Main.qml",
  "settings": "Settings.qml",
  "achievements": [],
  "vault": {}
}
```

### Основные поля

- `id` — обязателен, уникален; `plugin-create.py` принимает `[a-z0-9][a-z0-9_-]{0,47}`. Им же
  называются настройки (`Config.plugins.data.<id>`) и папка.
- `name` — строка или `{ "ru": "…", "en": "…" }` (как в `Plugins.qml`, `I18n.label`).
- `version`, `author`, `description` — для карточки плагина и Plugin Studio.
- `icon` — имя иконки MephistoOS (`heart`, `lock`, `search`, `terminal`, `note`, `gauge`, …).
- `enabledByDefault` — `false` по умолчанию у пользовательских плагинов; включение хранится
  в `Config.plugins.enabled.<id>`.
- `core` — только для встроенных: всегда включён, не удаляется.

### Точки интеграции

Каждая точка — имя `.qml`-файла в папке плагина (либо описание в самом манифесте):

| Поле | Что получает | Примечания |
| --- | --- | --- |
| `main` | `plugin` | фоновый сервис, живёт пока плагин включён |
| `barWidget` | `plugin`, `screenName`, `barWindow` | кнопка на панели; `implicitWidth`/`implicitHeight` |
| `desktopWidget` | `plugin`, `screenName`, `widget` (`{uid, x, y, settings}`) | содержимое виджета рабочего стола; только `Item`, не окно; нужны `implicitWidth`/`implicitHeight`; можно `property bool wantVisible` |
| `sidebarWidget` | `plugin` | блок в боковой панели |
| `menuComponent` | `plugin`, `menu` | QML-пункт ПКМ-меню |
| `launcher` | `plugin` | провайдер поиска лаунчера; `pluginId` задаёт хост; опционально `prefix`, метод `query(text, …)` |
| `settings` | `plugin` | страница настроек плагина (вкладка в Настройках) |
| `menu` | — | статический список пунктов ПКМ-меню: `{ "label", "icon", "exec" }`, опционально `"url"` или `"settings"` (открыть страницу настроек); выполняется через `sh -c` в окружении приложений |

### `themes` — две одобренные темы

```json
"themes": ["classic", "relic"]
```

- `classic` — исходный пиксельный вид MephistoOS (Win98 / NEEDY GIRL OVERDOSE);
- `relic` — палитра Relic (багрянец, позолота, пергамент) поверх той же пиксельной сетки.

Правила Plugin Studio (`shell/scripts/plugin-studio.py`):

- у нового плагина должно быть ровно `["classic", "relic"]`;
- `["classic"]` или `["relic"]` допустимы для существующего плагина (тогда в карточке
  показывается предупреждение `Plugins.themeWarning`, если включена неподдерживаемая тема);
- пустой `themes` читается как `["classic"]`;
- устаревшее значение `"pixel"` читается как `"classic"`;
- `"mac"` (удалённый Golden Gate) и любые другие имена запрещены.

Тема вкл./выкл. берётся из `Skin.settingsSkin` (`classic`/`relic`), а флаг адского режима —
из `Theme.hell` (см. ниже).

### `realms` — heaven и hell

```json
"realms": ["heaven", "hell"]
```

Виджет рабочего стола должен рисовать оба мира: обычный (`Theme.hell === false`) и адский
(`Theme.hell === true`) с теми же данными и кнопками. Если `realms` не включает `"hell"`,
хост сам перекрашивает виджет шейдером `hell_widget`; если включает — виджет обязан сам
читать `Theme.hell`/`Theme.realm`. Plugin Studio проверяет это правило и гоняет черновик
в `classic`, `relic` и `classic + hell` (offscreen в bubblewrap).

### `achievements` (опционально)

Список достижений плагина:

```json
[{ "id": "poke-100", "name": { "ru": "Хватит тыкать", "en": "Stop poking" },
   "desc": { "ru": "…", "en": "…" }, "goal": 100, "tier": 2, "icon": "heart" }]
```

`goal` — сколько шагов нужно (по умолчанию 1), `tier` — сложность. В коде плагина:
`plugin.achieve(id)`, `plugin.progress(id, n)`, `plugin.achieved(id)` (см. `Achievements.qml`).

### `vault` (опционально)

Описание хранилища паролей для плагинов-менеджеров (`bitwarden`, `onepassword`, `rbw`):
`{ "entry": "vault.py", "id": "bw", "packageManager": "pacman"|"aur", "package": "…", "docs": "…" }`.

## Объект `plugin` в QML

Каждый хост передаёт компоненту плагина объект `plugin` (`Plugins.context(p)`):

| Член | Назначение |
| --- | --- |
| `plugin.id` | id плагина |
| `plugin.dir` | абсолютный путь к папке плагина |
| `plugin.manifest` | разобранный `manifest.json` (+ `bundled`, `dir`) |
| `plugin.url(rel)` | `file://`-URL файла плагина (учитывает `loadDirs` после Reload) |
| `plugin.settings()` | весь объект настроек плагина (`Config.plugins.data.<id>`) |
| `plugin.get(key, default)` | одно значение настроек |
| `plugin.set(key, value)` | сохранить значение (реактивно, переживает перезапуск) |
| `plugin.achieve(id)` / `plugin.progress(id, n)` / `plugin.achieved(id)` | достижения |

Общие контролы (`PxButton`, `PxToggle`, `PxSlider`, `PxField`, `PxText`, `PxCombo`,
`PxSegmented`, `SkinCard`, …) берут тему из `settingsSkin` родителя; хосты уже выставляют его
из `Skin.settingsSkin`. В своих компонентах можно явно писать
`property string settingsSkin: Skin.settingsSkin`.

## Theme API (`qs.services.Skin` и `qs.config.Theme`)

Единственный источник цветов, шрифтов и размеров. **Не хардкодьте** цвета (`"#ff00aa"`),
семейства шрифтов, `I18n.exe()` и не задавайте `Image` без `sourceSize` — Plugin Studio это
отклоняет.

```qml
import QtQuick
import qs.config
import qs.services
import qs.widgets

Column {
    spacing: Skin.spacing
    PxText { text: "Заголовок"; kind: "title"; color: Skin.text }
    SkinCard {
        width: Skin.px(180)
        PxButton { text: Theme.hell ? "Ещё душу" : "+1"; accent: !Theme.hell; hell: Theme.hell }
    }
}
```

### `Skin` — активный облик

| Член | Значение |
| --- | --- |
| `Skin.skinName` | `"classic"` или `"relic"` (учитывает `Skin.force` в проверке Studio) |
| `Skin.settingsSkin` | то же, что читают общие контролы |
| `Skin.force` | `""` \| `"classic"` \| `"relic"` — только для Plugin Studio HARNESS |
| `Skin.name` | `"hell"` в аду, иначе `skinName` |
| `Skin.hell` | `Theme.hell` (адский режим) |
| `Skin.pixel`, `Skin.mac`, `Skin.macWidgets`, `Skin.glass` | legacy-флаги: `pixel` всегда `true`, остальные `false` |
| `Skin.dark` | тёмный ли интерфейс |
| `Skin.accent`, `Skin.accentText`, `Skin.text`, `Skin.textDim`, `Skin.textFaint` | цвета текста и акцента (в аду — палитра `Theme.hell*`) |
| `Skin.surface`, `Skin.surfaceAlt`, `Skin.sunken`, `Skin.separator`, `Skin.hover` | поверхности: карточка, группа, углубление, разделитель, наведение |
| `Skin.danger`, `Skin.ok`, `Skin.warn`, `Skin.shadow` | служебные цвета |
| `Skin.mix(a, b, t)` | смешать цвета (`Theme.mix`) |
| `Skin.ink(screenName)` | цвет текста на панели экрана |
| `Skin.font`, `Skin.titleFont`, `Skin.mono` | семейства шрифтов |
| `Skin.fontSize(role)`, `Skin.smallSize`, `Skin.textSize`, `Skin.titleSize`, `Skin.bigSize` | размеры по роли (`small`, `body`, `title`, `big`, `huge`) |
| `Skin.renderType` | `Text.NativeRendering` |
| `Skin.px(n)` | длина на пиксельной сетке (2 pt = 1 арт-пиксель `Theme.u`) |
| `Skin.spacing`, `Skin.padding`, `Skin.radius`, `Skin.cardRadius`, `Skin.controlHeight`, `Skin.iconSize` | метрики |
| `Skin.title(name)` | имя окна/виджета с окончанием `.exe` (из настроек) |
| `Skin.ms(v)` | длительность с учётом «Настройки → Движение» |
| `Skin.reduceTransparency` | включено ли уменьшение прозрачности |

### `Theme` — токены и адский мир

- Повседневные цвета и шрифты: `Theme.face`, `Theme.faceAlt`, `Theme.sunken`, `Theme.edge`,
  `Theme.text`, `Theme.textDim`, `Theme.accent`, `Theme.accent2`, `Theme.accent3`,
  `Theme.selectText`, `Theme.fontBody`, `Theme.fontTitle`, `Theme.fontMono`, `Theme.u`
  (размер арт-пикселя), `Theme.pad`, `Theme.fs`, `Theme.size*`.
- Тематические переключатели: `Theme.settingsUi`/`Theme.skin` (`services/Skin.qml`),
  `Theme.settingsSkinFor(item)` — какая тема действует для конкретного элемента.
- Ад (`Theme.hell === true`): `Theme.hellFace`, `Theme.hellFaceAlt`, `Theme.hellSunken`,
  `Theme.hellEdge`, `Theme.hellBody`, `Theme.hellText`, `Theme.hellTextDim`, `Theme.hellAccent`,
  `Theme.hellFlame`, `Theme.fontHell`, `Theme.hellPx(...)`, `Theme.hellCovers(text)` — готический
  шрифт покрывает ли текст; `Theme.realm` (`"heaven"`/`"hell"`) выставляется хостом/Studio.
- Свет/тьма: `Theme.dark`, `Theme.night`, `Theme.appearanceMode`.

Правило: **привязывайтесь** к этим свойствам, не копируйте значения в константы — тема,
свет/тьма, ад, масштаб шрифта и прозрачность меняются во время работы.

## Проверка и публикация

- **Plugin Studio** (Настройки → Плагины → «Создать»/«Улучшить») генерирует плагин по
  контракту, валидирует файлы (`validate_files` в `shell/scripts/plugin-studio.py`) и
  запускает HARNESS: загружает каждую точку интеграции в `classic`/`relic`, а виджет стола —
  ещё и в аду, offscreen в bubblewrap.
- Ручная проверка QML: `shell/scripts/qml-check.sh` (нужен `QtWebEngine` для окон `island`/`lens`),
  статические проверки: `shell/scripts/static-checks.sh shell`.
- Готовые примеры для чтения: `shell/plugins/cat/` (панель + настройки),
  `shell/plugins/stream-stats/` (виджет стола + панель + сервис), `shell/plugins/web-search/`
  (лаунчер), `shell/plugins/celestia/` (все точки сразу).
