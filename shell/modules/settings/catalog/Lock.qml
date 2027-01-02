// The settings once in LockPage.qml (converted 23.10.2026 into the catalog, modules/settings/kit);
// from now on this file is where these settings live.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.widgets
import qs.modules.idle
import qs.modules.settings.kit

CatPage {
    id: lockPage
    heading: I18n.t("Блокировка и заставка", "Lock and idle screen")
    subtitle: I18n.t("Экран блокировки и заставка, когда ты отошёл. Любая клавиша возвращает стол.", "The lock screen and the idle screen. Any key brings the desktop back.")
    CatGroup {
        name: "lock-screen"
        title: I18n.t("Экран блокировки", "Lock screen")
        icon: "lock"
        CatChoice {
            id: lookRow
            label: I18n.t("Облик", "Look")
            hint: I18n.t("Облики MephistoOS: простая «Мозаика», замок и угли, готический медальон, MephistoOS 98, светлое святилище и эфирная заставка.", "MephistoOS looks: plain Mosaic, the ember-lit castle, a gothic medallion, MephistoOS 98, a bright sanctuary and a broadcast waiting screen.")
            preview: "LockScreen"
            model: [
                {
                    "label": I18n.t("Как тема", "As the theme"),
                    "value": "theme"
                },
                {
                    "label": I18n.t("Классика 16-bit", "Classic 16-bit"),
                    "value": "classic"
                },
                {
                    "label": I18n.t("Мозаика", "Mosaic"),
                    "value": "mosaic"
                },
                {
                    "label": "MephistoOS",
                    "value": "mephisto"
                },
                {
                    "label": I18n.t("Готика", "Gothic"),
                    "value": "gothic"
                },
                {
                    "label": "2004",
                    "value": "2004"
                },
                {
                    "label": I18n.t("Святилище", "Sanctuary"),
                    "value": "sanctuary"
                },
                {
                    "label": I18n.t("Эфир", "Broadcast"),
                    "value": "broadcast"
                }
            ]
            currentValue: ["theme", "classic", "mosaic", "mephisto", "gothic", "2004", "sanctuary", "broadcast"].includes(Config.lock.style) ? Config.lock.style : Config.lock.style === "heaven" ? "sanctuary" : Config.lock.style === "ngo" ? "broadcast" : "mephisto"
            onActivated: v => {
                Config.lock.style = v;
                const found = model.find(m => m.value === v);
                lookRow.show(v, found ? found.label : v);
            }
        }
        CatButton {
            present: !!Config.lock.wallpaper
            label: I18n.t("Свои обои блокировки", "A wallpaper of its own")
            hint: Wallpapers.lockOwn ? Wallpapers.nameOf(Wallpapers.lockOwn) : I18n.t("картинки больше нет, показываются обои стола", "the picture is gone: the desktop's wallpaper is shown")
            compact: true
            text: I18n.t("Как на столе", "Same as the desktop")
            icon: "close"
            onClicked: Config.lock.wallpaper = ""
        }
        CatChoice {
            present: Quickshell.screens.length > 1
            label: I18n.t("Где вводить пароль", "Where the password goes")
            hint: I18n.t("«На главном» — всегда на главном экране; «Где фокус» — там, где мышь.", "Main screen: always on the main screen. Focus: where the pointer is.")
            model: [
                {
                    "label": I18n.t("На главном", "Main screen"),
                    "value": "main"
                },
                {
                    "label": I18n.t("Где фокус", "Focus"),
                    "value": "focus"
                }
            ]
            currentValue: Config.lock.passwordOn === "focus" ? "focus" : "main"
            onActivated: v => Config.lock.passwordOn = v
        }
        CatChoice {
            label: I18n.t("Размер окна входа", "Login window size")
            hint: I18n.t("крупнее остальной оболочки; пиксели остаются целыми", "bigger than the rest of the shell; the pixels stay whole")
            model: [1, 1.5, 2].map(v => ({
                        "label": "×" + v,
                        "value": v
                    }))
            currentValue: Config.lock.size
            onActivated: v => Config.lock.size = v
        }
        CatChoice {
            id: fxRow
            label: I18n.t("Разблокировка", "Unlock")
            hint: I18n.t("как экран блокировки уходит с рабочего стола: «Авто» — пиксели, как в MephistoOS 98", "how the lock leaves the desktop: Auto is pixels, as in MephistoOS 98")
            preview: "LockScreen"
            combo: true
            model: [
                {
                    "label": I18n.t("Авто (по облику)", "Auto (the look's own)"),
                    "value": "auto"
                },
                {
                    "label": I18n.t("Пиксели", "Pixels"),
                    "value": "pixels"
                },
                {
                    "label": I18n.t("Плавление (DOOM)", "Melt (DOOM)"),
                    "value": "melt"
                },
                {
                    "label": I18n.t("ТВ", "TV"),
                    "value": "crt"
                },
                {
                    "label": I18n.t("Без анимации", "None"),
                    "value": "none"
                }
            ]
            currentValue: ["auto", "pixels", "melt", "crt", "none"].includes(Config.lock.unlockFx) ? Config.lock.unlockFx : "auto"
            onActivated: v => {
                Config.lock.unlockFx = v;
                const fx = v === "auto" ? "pixels" : v;
                if (fx !== "none")
                    fxRow.show("fx:" + fx, I18n.t("разблокировка", "unlock"));
            }
        }
        CatButton {
            text: I18n.t("Предпросмотр", "Preview")
            icon: "sparkle"
            onClicked: {
                lockPage.nav.settingsOpen = false;
                Shell.lockPreview = true;
            }
            CatButton {
                text: I18n.t("Показать вход", "Show the unlock")
                icon: "lock"
                onClicked: {
                    lockPage.nav.settingsOpen = false;
                    Shell.lockPreviewDemo = "mephisto";
                    Shell.lockPreview = true;
                }
            }
            CatButton {
                text: I18n.t("Заблокировать", "Lock now")
                icon: "lock"
                onClicked: Shell.lock()
            }
        }
        CatNote {
            dim: true
            text: I18n.t("В предпросмотре пароль не проверяется: пустой Enter показывает ошибку, любой текст — вход. Esc закрывает.", "The preview never checks a password: an empty Enter shows the mistake, any text the unlock. Esc closes it.")
        }
    }
    CatGroup {
        name: "lock-stream"
        title: I18n.t("Эфир на блокировке", "Broadcast on the lock screen")
        icon: "camera"
        CatToggle {
            label: I18n.t("Включить эфирную заставку", "Enable the broadcast screen")
            hint: I18n.t("экран блокировки в стиле MephistoOS: чат, счётчики и размытый повтор; отдельный облик «Эфир» доступен выше", "MephistoOS broadcast lock screen: chat, counters and a blurred replay; its separate Broadcast look is above")
            checked: Config.lock.stream
            onToggled: c => Config.lock.stream = c
        }
        CatToggle {
            enabled: Config.lock.stream
            label: I18n.t("Сообщения чата и события", "Chat and stream events")
            checked: Config.lock.streamAlerts
            onToggled: c => Config.lock.streamAlerts = c
        }
        CatToggle {
            enabled: Config.lock.stream
            label: I18n.t("Счётчики эфира", "Stream counters")
            hint: I18n.t("показывать показатели активности заставки", "show the lock screen's activity counters")
            checked: Config.lock.streamMeters
            onToggled: c => Config.lock.streamMeters = c
        }
        CatToggle {
            enabled: Config.lock.stream
            label: I18n.t("Итоги после разблокировки", "Highlights after unlock")
            hint: I18n.t("короткая подборка событий сессии блокировки", "a short recap of the lock screen session")
            checked: Config.lock.highlights
            onToggled: c => Config.lock.highlights = c
        }
        CatToggle {
            enabled: Config.lock.stream
            label: I18n.t("Размытый видеоповтор", "Blurred video replay")
            hint: I18n.t("случайное видео из выбранной папки; показывается размытым и без звука, если экран не передаётся в OBS", "a random video from the selected folder, blurred and silent; hidden when the screen is being streamed in OBS")
            checked: Config.lock.replay
            onToggled: c => Config.lock.replay = c
        }
        CatSlider {
            enabled: Config.lock.stream && Config.lock.replay
            label: I18n.t("Показывать повтор через", "Show replay after")
            from: 5
            to: 300
            stepSize: 5
            value: Config.lock.replayDelay
            suffix: I18n.t(" с", " s")
            onMoved: v => Config.lock.replayDelay = Math.round(v)
        }
        CatField {
            enabled: Config.lock.stream && Config.lock.replay
            label: I18n.t("Папка с видео", "Video folder")
            hint: I18n.t("пусто — используется ~/Videos", "leave empty to use ~/Videos")
            text: Config.lock.replayDir
            placeholder: "~/Videos"
            onEdited: Config.lock.replayDir = text
        }
        CatField {
            enabled: Config.lock.stream
            label: I18n.t("Подпись эфира", "Broadcast title")
            hint: I18n.t("строка над заставкой; пусто — текст по умолчанию", "caption above the screen; empty uses the default")
            text: Config.lock.streamTitle
            placeholder: I18n.t("скоро вернусь ♡", "be right back ♡")
            onEdited: Config.lock.streamTitle = text
        }
    }
    CatGroup {
        // services/Awake: a Wayland idle inhibitor — niri then never counts the system idle
        name: "awake"
        title: I18n.t("Не засыпать", "Stay awake")
        icon: "coffee"
        CatToggle {
            label: I18n.t("Не засыпать сейчас", "Stay awake now")
            hint: Awake.active ? I18n.t("сейчас не засыпает: ", "awake now: ") + Awake.reasonText : I18n.t("ни заставки, ни блокировки, ни сна, пока включено; после перезапуска оболочки выключено", "No idle screen, lock or sleep while on; off again after a shell restart")
            checked: Awake.manual
            onToggled: c => Awake.set(c ? "on" : "off")
        }
        CatToggle {
            label: I18n.t("Во время стрима", "While streaming")
            hint: I18n.t("пока включён стрим-режим (сам по OBS или вручную)", "While stream mode is on (by OBS or by hand)")
            checked: Config.idle.awakeStream
            onToggled: c => Config.idle.awakeStream = c
        }
        CatToggle {
            label: I18n.t("Когда окно на весь экран", "While a window is full-screen")
            hint: I18n.t("видео, игра — любое окно размером с монитор на видимом столе", "A video, a game — any window as big as its monitor on a visible workspace")
            checked: Config.idle.awakeFullscreen
            onToggled: c => Config.idle.awakeFullscreen = c
        }
        CatToggle {
            label: I18n.t("Программы могут не гасить экран", "Programs may keep the screen on")
            hint: Awake.reason === "app" ? I18n.t("сейчас просит: ", "asking now: ") + Awake.apps.map(a => a.app).join(", ") : I18n.t("видео в обычном окне, показ слайдов, звонок", "A video in an ordinary window, a slide show, a call")
            checked: Config.idle.awakeApps
            onToggled: c => Config.idle.awakeApps = c
        }
    }
    CatGroup {
        name: "lock-details"
        title: I18n.t("Детали блокировки", "Lock screen details")
        icon: "sparkle"
        CatToggle {
            id: reactRow
            label: I18n.t("Реакции на ввод", "Typing reactions")
            hint: I18n.t("дрожь и красная рамка при ошибке, золотой отклик при входе; без реакции экран просто ждёт пароль", "a shake and a red frame on a mistake, a golden glow on unlock; without it the screen simply waits for the password")
            preview: "LockScreen"
            checked: Config.lock.reactions
            onToggled: c => {
                Config.lock.reactions = c;
                if (c)
                    reactRow.show("reactions", I18n.t("реакции", "reactions"));
            }
        }
        CatToggle {
            id: indRow
            label: I18n.t("Индикаторы", "Indicators")
            hint: I18n.t("Caps Lock, раскладка, заряд, сколько заблокировано, новые уведомления (только число)", "Caps Lock, layout, battery, time locked, new notifications (count only)")
            preview: "LockScreen"
            checked: Config.lock.indicators
            onToggled: c => {
                Config.lock.indicators = c;
                if (c)
                    indRow.show("indicators", I18n.t("индикаторы", "indicators"));
            }
        }
        CatToggle {
            label: I18n.t("Уведомления", "Notifications")
            hint: I18n.t("что пришло, пока экран заблокирован: приложение и от кого, стопкой справа. Клик — откроется после входа, смахнуть — убрать", "what came while locked: the app and who, a stack on the right. Click: opens once unlocked; swipe: gone")
            preview: "LockScreen"
            checked: Config.lock.notifs
            onToggled: c => Config.lock.notifs = c
        }
        CatToggle {
            visible: Config.lock.notifs
            label: I18n.t("Текст уведомлений", "Notification text")
            hint: I18n.t("показывать и сам текст. Его увидит любой у компьютера; в эфире и при записи OBS он скрыт всегда", "show the text too. Anyone at the computer sees it; on air or while OBS records it is always hidden")
            checked: Config.lock.notifsText
            onToggled: c => Config.lock.notifsText = c
        }
        CatToggle {
            label: I18n.t("Логотип", "Logo")
            hint: I18n.t("логотип MephistoOS над часами (какой — «Пуск» → «Кнопка «Пуск» и логотип»)", "the MephistoOS logo above the clock (pick one in Start → The Start button and the logo)")
            checked: Config.lock.logo
            onToggled: c => Config.lock.logo = c
        }
    }
    CatGroup {
        id: sddmGroup
        name: "login-screen"
        wide: true
        title: I18n.t("Экран входа", "Login screen")
        icon: "monitor"
        property var info: ({})
        property string palette: "system"
        property string pick: "mephisto"           // the look shown in the preview
        property string screenKind: "wide"
        property string log: ""
        readonly property string previewDir: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/mephistoos/sddm/preview"
        readonly property var lookAliases: ({ "heaven": "sanctuary", "hell": "inferno", "stream": "broadcast" })
        function canonicalLook(id) { return lookAliases[id] || id; }
        readonly property var looks: [
            {
                "id": "classic",
                "icon": "window",
                "name": I18n.t("Классика 16-bit", "Classic 16-bit"),
                "hint": I18n.t("уютный 16-битный ночной стол с CRT-монитором, лампой, паром от кофе и живым пиксельным котом", "cozy 16-bit night desk with a CRT monitor, warm lamp, steaming coffee and a reactive pixel cat")
            },
            {
                "id": "mosaic",
                "icon": "grid",
                "name": I18n.t("Мозаика", "Mosaic"),
                "hint": I18n.t("обои, тонкие часы, круглый портрет и одно поле, как в теме «Мозаика»", "the wallpaper, a light clock, a round portrait and one field, as in the Mosaic theme")
            },
            {
                "id": "mephisto",
                "icon": "sparkle",
                "name": "MephistoOS",
                "hint": I18n.t("тёмный замок под кровавой луной, угли и панель входа в стиле системы", "a dark castle under a blood moon, embers and a system-style login panel")
            },
            {
                "id": "gothic",
                "icon": "lock",
                "name": I18n.t("Готика", "Gothic"),
                "hint": I18n.t("бронзовый медальон с портретом, кольца отвечают на пароль; серифные часы, чёткие обои", "a bronze portrait medallion whose rings answer the password; serif clock, sharp wallpaper")
            },
            {
                "id": "retro",
                "icon": "monitor",
                "name": "MephistoOS 98",
                "hint": I18n.t("Y2K-рабочий стол: окно входа, «Пуск», ошибка как в 98-й", "a Y2K desktop: the logon dialog, Start, the error box of ’98")
            },
            {
                "id": "quiet",
                "icon": "moon",
                "name": I18n.t("Тишина", "Quiet"),
                "hint": I18n.t("только обои, большие часы и одно тонкое поле", "just the wallpaper, a big clock and one slim field")
            },
            {
                "id": "sanctuary",
                "icon": "star",
                "name": I18n.t("Святилище", "Sanctuary"),
                "hint": I18n.t("светлый камень, золото и знак MephistoOS", "pale stone, gold and the MephistoOS sigil")
            },
            {
                "id": "inferno",
                "icon": "fire",
                "name": I18n.t("Инферно", "Inferno"),
                "hint": I18n.t("тёмное железо, угли и кровавый свет MephistoOS", "dark iron, embers and MephistoOS bloodlight")
            },
            {
                "id": "broadcast",
                "icon": "signal",
                "name": I18n.t("Эфир", "Broadcast"),
                "hint": I18n.t("заставка скорого начала эфира в стиле MephistoOS", "a MephistoOS-styled starting-soon screen")
            }
        ]
        readonly property bool canSwitch: info.installed === true && info.user === true && info.walls === true
        Component.onCompleted: sddmStatus.running = true
        onPaletteChanged: previewBuild.start()
        Process {
            id: sddmStatus
            command: ["python3", Quickshell.shellDir + "/scripts/sddm-theme.py", "status"]
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        sddmGroup.info = JSON.parse(text);
                        const installedLook = sddmGroup.canonicalLook(sddmGroup.info.look || "");
                        if (sddmGroup.info.look && sddmGroup.looks.some(l => l.id === installedLook))
                            sddmGroup.pick = installedLook;
                    } catch (e) {}
                    previewBuild.start();
                }
            }
        }
        // the theme for the preview, built like the real one (the colours, the wallpapers)
        Process {
            id: previewBuild
            property bool again: false
            function start() {
                if (running) {
                    again = true;
                    return;
                }
                command = ["python3", Quickshell.shellDir + "/scripts/sddm-theme.py", "build", "--out", sddmGroup.previewDir, "--palette", sddmGroup.palette, "--look", sddmGroup.pick, "--wallpaper", Wallpapers.loginWalls()[0] || "", "--tall", Wallpapers.loginWalls()[1] || ""];
                running = true;
            }
            onExited: code => {
                if (again) {
                    again = false;
                    start();
                    return;
                }
                if (code === 0)
                    preview.stamp++;
            }
        }
        Process {
            id: sddmInstall
            command: ["python3", Quickshell.shellDir + "/scripts/sddm-theme.py", "install", "--palette", sddmGroup.palette, "--look", sddmGroup.pick, "--wallpaper", Wallpapers.loginWalls()[0] || "", "--tall", Wallpapers.loginWalls()[1] || ""]
            stderr: StdioCollector {
                onStreamFinished: if (text.trim() !== "")
                    sddmGroup.log = text.trim().split("\n").slice(-1)[0]
            }
            onExited: code => {
                sddmGroup.log = code === 0 ? I18n.t("готово: тема входа установлена", "done: the login theme is installed") : sddmGroup.log || I18n.t("не вышло (пароль не введён?)", "it did not work (no password given?)");
                sddmStatus.running = true;
            }
        }
        // a look for the installed theme: walls/theme.conf.user, no password
        Process {
            id: sddmLook
            command: ["python3", Quickshell.shellDir + "/scripts/sddm-theme.py", "look", sddmGroup.pick, "--palette", sddmGroup.palette]
            stdout: StdioCollector {
                onStreamFinished: {
                    let r = {};
                    try {
                        r = JSON.parse(text);
                    } catch (e) {}
                    const picked = sddmGroup.looks.find(l => l.id === sddmGroup.pick) || { "name": sddmGroup.pick };
                    sddmGroup.log = r.set ? I18n.t("готово: при следующем входе — «", "done: the next login shows “") + picked.name + I18n.t("»", "”") : I18n.t("не вышло — обновите тему входа кнопкой рядом", "it did not work: update the login theme with the button beside it");
                    sddmStatus.running = true;
                }
            }
        }
        CatNote {
            dim: true
            text: I18n.t("Как выглядит вход в систему. Ниже — живой образец. Пароль администратора спросят только в первый раз.", "How the login screen looks, live below. The admin password is asked only the first time.")
        }
        // the looks: a card each; the one picked plays below
        CatCustom {
            wide: true
            CatBox {
                Flow {
                    width: parent.width
                    spacing: Theme.u * 4
                    Repeater {
                        model: sddmGroup.looks
                        Item {
                            id: card
                            required property var modelData
                            readonly property bool picked: sddmGroup.pick === modelData.id
                            readonly property bool current: sddmGroup.info.installed === true && sddmGroup.canonicalLook(sddmGroup.info.look || "") === modelData.id
                            width: Math.floor((parent.width - Theme.u * 8) / 3)
                            height: cardCol.implicitHeight + Theme.u * 10
                            PxBox {
                                anchors.fill: parent
                                sunken: card.picked
                                color: card.picked ? Theme.mix(Theme.toneFor("face", parent), Theme.accent, 0.22) : cm.containsMouse ? Theme.mix(Theme.toneFor("face", parent), Theme.accent, 0.1) : Theme.toneFor("face", parent)
                                edgeColor: card.picked ? Theme.accent : Theme.toneFor("edge", parent)
                            }
                            Column {
                                id: cardCol
                                x: Theme.u * 5
                                y: Theme.u * 5
                                width: parent.width - Theme.u * 10
                                spacing: Theme.u * 2
                                Row {
                                    width: parent.width
                                    spacing: Theme.u * 3
                                    PxIcon {
                                        id: lookIcon
                                        name: card.modelData.icon
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    PxText {
                                        // a narrow card elides the name: "· now" stays inside it
                                        width: Math.max(0, Math.min(implicitWidth, parent.width - lookIcon.width - parent.spacing - (nowMark.visible ? nowMark.width + parent.spacing : 0)))
                                        elide: Text.ElideRight
                                        text: card.modelData.name
                                        font.bold: true
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                    PxText {
                                        id: nowMark
                                        visible: card.current
                                        text: I18n.t("· сейчас", "· now")
                                        kind: "tiny"
                                        color: Theme.accent
                                        anchors.verticalCenter: parent.verticalCenter
                                    }
                                }
                                PxText {
                                    width: parent.width
                                    text: card.modelData.hint
                                    kind: "tiny"
                                    dim: true
                                    wrapMode: Text.Wrap
                                }
                            }
                            MouseArea {
                                id: cm
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: sddmGroup.pick = card.modelData.id
                            }
                        }
                    }
                }
            }
        }
        // the live preview and what to show on it
        CatCustom {
            wide: true
            CatBox {
                // the live preview and what to show on it
                PxBox {
                    width: parent.width
                    height: preview.height + Theme.u * 6
                    sunken: true
                    largeRelicFrame: true        // its height follows the inset
                    color: Theme.toneFor("sunken", parent)
                    SddmPreview {
                        id: preview
                        x: Theme.u * 3
                        y: Theme.u * 3
                        width: parent.width - Theme.u * 6
                        look: sddmGroup.pick
                        screenKind: sddmGroup.screenKind
                        themeDir: stamp > 0 ? sddmGroup.previewDir : ""
                    }
                    PxText {
                        anchors.centerIn: parent
                        visible: !preview.ready
                        text: previewBuild.running ? I18n.t("собираю предпросмотр…", "building the preview…") : I18n.t("предпросмотра нет", "no preview")
                        dim: true
                    }
                }
            }
        }
        CatCustom {
            wide: true
            CatBox {
                Row {
                    spacing: Theme.u * 4
                    PxSegmented {
                        model: [
                            {
                                "label": I18n.t("Экран", "Screen"),
                                "value": "wide"
                            },
                            {
                                "label": I18n.t("Вертикальный", "Portrait"),
                                "value": "tall"
                            },
                            {
                                "label": I18n.t("Второй экран", "Second screen"),
                                "value": "cam"
                            }
                        ]
                        currentValue: sddmGroup.screenKind
                        onActivated: v => sddmGroup.screenKind = v
                    }
                    PxButton {
                        text: I18n.t("Ошибка", "Mistake")
                        icon: "warn"
                        enabled: preview.ready && sddmGroup.screenKind !== "cam"
                        onClicked: preview.failed()
                    }
                    PxButton {
                        text: I18n.t("Вход", "Log in")
                        icon: "lock"
                        enabled: preview.ready && sddmGroup.screenKind !== "cam"
                        onClicked: preview.succeeded()
                    }
                }
            }
        }
        CatToggle {
            label: I18n.t("Обои как на рабочем столе", "Wallpaper as on the desktop")
            hint: sddmGroup.info.installed && sddmGroup.info.walls === false ? I18n.t("тема поставлена раньше — обновите её, чтобы обои менялись без пароля", "the theme predates this: update it so the wallpaper can follow without a password") : I18n.t("сменили обои — экран входа подхватит их сам: горизонтальным экранам горизонтальные, вертикальным вертикальные", "change the wallpaper and the login screen takes it too: landscape screens the landscape one, portrait screens the portrait one")
            checked: Config.lock.sddmWalls
            onToggled: c => Config.lock.sddmWalls = c
        }
        CatCustom {
            wide: true
            CatBox {
                Row {
                    spacing: Theme.u * 4
                    // the theme is in place and knows the looks: just switch, no password
                    PxButton {
                        visible: sddmGroup.canSwitch
                        text: I18n.t("Поставить этот облик", "Use this look")
                        icon: "sparkle"
                        accent: true
                        enabled: !sddmLook.running && (sddmGroup.pick !== sddmGroup.canonicalLook(sddmGroup.info.look || "") || sddmGroup.palette !== sddmGroup.info.palette)
                        onClicked: {
                            sddmGroup.log = "";
                            sddmLook.running = true;
                        }
                    }
                    PxButton {
                        text: sddmGroup.info.installed ? I18n.t("Обновить тему входа", "Update the login theme") : I18n.t("Установить тему входа", "Install the login theme")
                        icon: "download"
                        accent: !sddmGroup.canSwitch
                        enabled: !sddmInstall.running && sddmGroup.info.sddm !== false
                        onClicked: {
                            sddmGroup.log = I18n.t("ставлю… (спросит пароль)", "installing… (asks for the password)");
                            sddmInstall.running = true;
                        }
                    }
                }
            }
        }
        CatNote {
            text: sddmGroup.log !== "" ? sddmGroup.log : sddmGroup.info.sddm === false ? I18n.t("SDDM не установлен", "SDDM is not installed") : sddmGroup.info.installed && !sddmGroup.canSwitch ? I18n.t("тема входа старая: обновите её один раз — дальше облики меняются без пароля", "the login theme is an old one: update it once, then the looks change without a password") : I18n.t("сейчас: ", "now: ") + (sddmGroup.info.current || "—") + (sddmGroup.info.current === "mephistoos" ? " · " + ((sddmGroup.looks.find(l => l.id === sddmGroup.canonicalLook(sddmGroup.info.look || "")) || {}).name || "") : "")
            dim: sddmGroup.log === ""
        }
    }
    CatGroup {
        name: "idle-screen"
        title: I18n.t("Заставка", "Screensaver")
        advanced: true
        icon: "moon"
        CatChoice {
            label: I18n.t("Эффект", "Effect")
            combo: true
            model: [{
                    "label": I18n.t("Случайный", "Random"),
                    "value": "random"
                }].concat(Idle.effects.map(e => ({
                        "label": ({
                                "decrypt": I18n.t("Расшифровка", "Decrypt"),
                                "rain": I18n.t("Дождь", "Rain"),
                                "beams": I18n.t("Лучи", "Beams"),
                                "wave": I18n.t("Волна", "Wave"),
                                "typewriter": I18n.t("Печатная машинка", "Typewriter"),
                                "hearts": I18n.t("Сердечки", "Hearts"),
                                "glitch": I18n.t("Глитч", "Glitch")
                            })[e],
                        "value": e
                    })))
            currentValue: Config.idle.effect
            onActivated: v => Config.idle.effect = v
        }
        CatChoice {
            label: I18n.t("Цвета", "Colours")
            model: [
                {
                    "label": I18n.t("Тема", "Theme"),
                    "value": "accent"
                },
                {
                    "label": I18n.t("Белый", "White"),
                    "value": "mono"
                },
                {
                    "label": I18n.t("Радуга", "Rainbow"),
                    "value": "rainbow"
                }
            ]
            currentValue: Config.idle.colors
            onActivated: v => Config.idle.colors = v
        }
        CatToggle {
            label: I18n.t("Часы под текстом", "Clock below")
            checked: Config.idle.clock
            onToggled: c => Config.idle.clock = c
        }
        CatToggle {
            label: I18n.t("На всех экранах", "On every screen")
            checked: Config.idle.allScreens
            onToggled: c => Config.idle.allScreens = c
        }
        CatNote {
            text: I18n.t("Текст или ASCII-арт (пусто — логотип MephistoOS):", "Text or ASCII art (empty = MephistoOS logo):")
        }
        CatCustom {
            wide: true
            CatBox {
                PxTextArea {
                    width: parent.width
                    implicitHeight: Theme.u * 70
                    monospace: true
                    text: Config.idle.text
                    placeholder: Idle.defaultArt
                    onEdited: Config.idle.text = text
                }
            }
        }
        CatCustom {
            wide: true
            CatBox {
                PxBox {
                    width: parent.width
                    height: Theme.u * 90
                    sunken: true
                    color: Theme.mix(Qt.color("#000000"), Theme.accent, 0.035)
                    clip: true
                    AsciiArt {
                        anchors.centerIn: parent
                        text: Idle.text
                        maxWidth: parent.width - Theme.u * 10
                        maxHeight: parent.height - Theme.u * 10
                        effect: Config.idle.effect
                        palette: Config.idle.colors
                    }
                }
            }
        }
        CatCustom {
            wide: true
            CatBox {
                Row {
                    spacing: Theme.u * 4
                    PxButton {
                        text: I18n.t("Запустить", "Start now")
                        icon: "sparkle"
                        accent: true
                        onClicked: {
                            lockPage.nav.settingsOpen = false;
                            Idle.start();
                        }
                    }
                    PxButton {
                        visible: Config.idle.text !== ""
                        text: I18n.t("Вернуть логотип", "Restore logo")
                        icon: "refresh"
                        onClicked: Config.idle.text = ""
                    }
                }
            }
        }
    }
    CatGroup {
        name: "idle-aod"
        title: I18n.t("Always On Display на других экранах", "Always On Display on the other screens")
        icon: "clock"
        CatToggle {
            label: I18n.t("Вместо заставки — AOD", "AOD instead of the screensaver")
            hint: I18n.t("на всех экранах, кроме основного: время, музыка, уведомления на чёрном, тускло и почти неподвижно", "on every screen but the main one: time, music, notifications on black, dim and almost still")
            checked: Config.idle.aod
            onToggled: c => Config.idle.aod = c
        }
        CatToggle {
            label: I18n.t("Что играет", "What's playing")
            checked: Config.idle.aodMusic
            onToggled: c => Config.idle.aodMusic = c
            enabled: Config.idle.aod
        }
        CatToggle {
            label: I18n.t("Непрочитанные уведомления", "Unread notifications")
            checked: Config.idle.aodNotifications
            onToggled: c => Config.idle.aodNotifications = c
            enabled: Config.idle.aod
        }
        CatToggle {
            label: I18n.t("Заряд беспроводных", "Wireless charge")
            checked: Config.idle.aodDevices
            onToggled: c => Config.idle.aodDevices = c
            enabled: Config.idle.aod
        }
        CatButton {
            label: I18n.t("Посмотреть", "Try it")
            hint: I18n.t("включает заставку; мышь или клавиша — выйти", "starts the screensaver; the mouse or a key ends it")
            text: I18n.t("Показать", "Show")
            icon: "clock"
            onClicked: Idle.start()
        }
    }
}
