// Generated from modules/settings/pages/Y2kPage.qml by the settings-p5 converter;
// from now on this file is where these settings live.
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets
import qs.modules.y2k
import qs.modules.settings.kit

// Y2K bits: pixel glitter, the sound pack, loading screen and stream mode.
CatPage {
    id: page
    heading: I18n.t("MephistoOS 2000", "MephistoOS 2000")
    subtitle: I18n.t("Ретро-эффекты и стрим-режим: блёстки, загрузочный экран и приватность в эфире.", "Retro touches and stream mode: glitter, the loading screen and privacy while live.")
    readonly property var screenNames: Quickshell.screens.map(s => s.name)
    function toggleIn(list, name, on) {
        const l = (list || []).filter(n => n !== name);
        return on ? l.concat([name]) : l;
    }
    CatGroup {
        name: "stream-mode"
        title: I18n.t("Стрим-режим", "Stream mode")
        advanced: true
        icon: "monitor"
        CatButton {
            label: I18n.t("Сейчас", "Now")
            hint: StreamMode.active ? I18n.t("эфир: MephistoOS не лезет в кадр", "Live: MephistoOS stays out of the picture") : Config.stream.auto ? (StreamMode.obsUp ? I18n.t("OBS на связи, эфира нет", "OBS connected, not streaming") : StreamMode.obsAuth ? I18n.t("OBS просит пароль WebSocket — включи вход без пароля или сохрани пароль в OBS", "OBS wants a WebSocket password") : I18n.t("OBS не запущен или WebSocket-сервер выключен (Инструменты → Настройки WebSocket)", "OBS isn't running or its WebSocket server is off (Tools → WebSocket Server Settings)")) : I18n.t("выключен", "Off")
            icon: StreamMode.active ? "close" : "play"
            accent: !StreamMode.active
            confirm: true
            text: confirming ? I18n.t("Точно? Ещё раз", "Sure? Again") : StreamMode.active ? I18n.t("Выключить", "Switch off") : I18n.t("Включить вручную", "Switch on by hand")
            onConfirmed: StreamMode.set("toggle")
        }
        CatToggle {
            label: I18n.t("Включать сам, когда OBS в эфире", "On by itself while OBS is live")
            hint: I18n.t("включается, пока OBS ведёт трансляцию (obs-websocket, порт ", "On while OBS is streaming (obs-websocket, port ") + Config.stream.port + ")"
            checked: Config.stream.auto
            onToggled: c => Config.stream.auto = c
        }
        CatCustom {
            present: page.screenNames.length > 1
            label: I18n.t("Экраны в эфире", "Streamed screens")
            hint: I18n.t("ничего не выбрано — все; остальные экраны живут как обычно", "Nothing picked means all; the others carry on as usual")
            CatBox {
                Flow {
                    width: parent.width
                    spacing: Theme.u * 2
                    Repeater {
                        model: page.screenNames
                        PxButton {
                            required property string modelData
                            compact: true
                            checkable: true
                            checked: (Config.stream.screens || []).includes(modelData)
                            text: modelData
                            onClicked: Config.stream.screens = page.toggleIn(Config.stream.screens, modelData, checked)
                        }
                    }
                }
            }
        }
    }
    CatGroup {
        name: "stream-mode-more"
        title: I18n.t("Что меняется в эфире", "What changes while live")
        icon: "camera"
        CatToggle {
            label: I18n.t("Тишина", "Quiet")
            hint: I18n.t("звуки MephistoOS не попадут в эфир", "MephistoOS sounds stay off the stream")
            checked: Config.stream.mute
            onToggled: c => Config.stream.mute = c
        }
        CatToggle {
            label: I18n.t("«Не беспокоить»", "Do not disturb")
            hint: I18n.t("уведомления копятся в истории; после эфира всё как было", "Notifications wait in the history; back to normal after the stream")
            checked: Config.stream.dnd
            onToggled: c => Config.stream.dnd = c
        }
        CatToggle {
            label: I18n.t("Без эффектов", "No effects")
            hint: I18n.t("ни блёсток, ни загрузочного экрана на экранах в эфире", "No sparkles or loading screen on streamed screens")
            checked: Config.stream.effects
            onToggled: c => Config.stream.effects = c
        }
        // the stream's chat on screen (services/StreamChat): read from a chat reader's session log
        CatCustom {
            label: I18n.t("Чат на экране", "Chat on screen")
            hint: I18n.t("Папка, куда бот чата пишет сообщения эфира. Пусто — выключено.", "The folder a chat bot writes the stream's messages to. Empty: off.")
            CatBox {
                PxField {
                    width: Math.min(Theme.u * 110, parent.width)
                    text: Config.stream.chatLog
                    placeholder: "~/…/stream-logs"
                    kind: "mono"
                    input.onEditingFinished: Config.stream.chatLog = text.trim()
                }
            }
        }
        CatToggle {
            present: !!Config.stream.chatLog
            label: I18n.t("Сообщения на экране", "Messages on screen")
            hint: I18n.t("ник и текст на несколько секунд; платное сообщение — с сердечком. Поверх окон тоже, пока идёт эфир", "The nick and the text for a few seconds; a paid one with a heart. Over windows too while on air")
            checked: Config.stream.chatHalo !== false
            onToggled: c => Config.stream.chatHalo = c
        }
        CatToggle {
            present: !!Config.stream.chatLog
            label: I18n.t("Котики внизу экрана", "Cats along the bottom")
            hint: I18n.t("кто написал — пробегает котиком со своим ником по низу экрана в эфире; у постоянных зрителей корона", "Whoever writes runs along the bottom of the streamed screen as a cat with the nick; regulars wear a crown")
            checked: Config.stream.chatRunners !== false
            onToggled: c => Config.stream.chatRunners = c
        }
        CatToggle {
            present: !!Config.stream.chatLog && Config.stream.chatRunners !== false && Niri.nativeMinimize
            label: I18n.t("Котики только зрителям", "Cats for the viewers only")
            hint: I18n.t("котики видны в эфире, но не на твоём мониторе", "The cats show on stream but not on your monitor")
            checked: Config.stream.chatRunnersViewersOnly !== false
            onToggled: c => Config.stream.chatRunnersViewersOnly = c
        }
    }
    // privacy on stream (services/Privacy, the dotfiles' niri-cast-privacy): which apps are
    // black in the screencast while the mode is on
    CatGroup {
        name: "stream-privacy"
        title: I18n.t("Приватность в эфире", "Privacy on stream")
        icon: "eye"
        CatButton {
            label: I18n.t("Сейчас", "Now")
            hint: Privacy.error !== "" ? Privacy.error : Privacy.on ? (Privacy.hidden.length ? (Privacy.nativeLook ? I18n.t("в записи и трансляции закрыты: ", "Covered in recordings and on stream: ") : I18n.t("в записи и трансляции чёрные: ", "Black in recordings and on stream: ")) + Privacy.hidden.map(a => a.name).join(", ") : I18n.t("включена, но в списке ничего не отмечено", "On, but nothing in the list is ticked")) : I18n.t("выключена: в эфире видно всё. Win+Shift+X включает её с клавиатуры", "Off: the stream shows everything. Win+Shift+X switches it from the keyboard")
            icon: Privacy.on ? "close" : "eye"
            accent: !Privacy.on
            text: Privacy.on ? I18n.t("Выключить", "Switch off") : I18n.t("Включить", "Switch on")
            onClicked: Privacy.set("toggle")
        }
        CatToggle {
            label: I18n.t("Включать саму, когда OBS в эфире", "On by itself while OBS is live")
            hint: I18n.t("включается с началом трансляции и возвращается как было, когда она кончится", "On when the stream starts, back to what it was when it ends")
            checked: Config.stream.privacyAuto
            onToggled: c => Config.stream.privacyAuto = c
        }
        // what the viewers see, drawn into the stream by niri itself
        CatChoice {
            present: Privacy.nativeLook
            label: I18n.t("Что видят зрители", "What the viewers see")
            hint: I18n.t("на месте скрытого окна в эфире и на записи. Своя заглушка у программы — в списке ниже", "In the hidden window's place, on stream and in recordings. An app can have its own in the list below")
            combo: true
            model: Privacy.looks.map(l => ({
                        "label": Privacy.lookName(l),
                        "value": l
                    }))
            currentValue: Config.stream.privacyLook
            onActivated: v => {
                if (v === "image" && !Config.stream.privacyImage)
                    Privacy.pickImage("");
                else
                    Config.stream.privacyLook = v;
            }
        }
        CatButton {
            present: Privacy.nativeLook && Config.stream.privacyLook === "image"
            label: I18n.t("Картинка", "Picture")
            hint: Config.stream.privacyImage ? Config.stream.privacyImage.split("/").pop() : I18n.t("не выбрана — пока плашка", "None yet — the plate meanwhile")
            compact: true
            icon: "image"
            enabled: !Privacy.picking
            text: I18n.t("Выбрать…", "Choose…")
            onClicked: Privacy.pickImage("")
        }
        CatToggle {
            present: !Privacy.nativeLook
            label: I18n.t("Плашка «Privacy ON» для зрителей", "«Privacy ON» plate for the viewers")
            hint: I18n.t("Зрители видят плашку вместо окна. В OBS добавь «Захват окна» → «MephistoOS · Privacy для OBS».", "Viewers see a plate instead of the window. In OBS add Window Capture → MephistoOS · Privacy.")
            checked: Config.stream.privacyPlates
            onToggled: c => Config.stream.privacyPlates = c
        }
        CatNote {
            dim: true
            text: Privacy.nativeLook ? I18n.t("Окна отмеченных программ в эфире закрыты заглушкой, у тебя — как обычно. Win+Ctrl+Shift+X — добавить или убрать программу в фокусе, Win+Ctrl+X — показать её в эфире на время.", "The ticked apps' windows are covered on stream and look as usual to you. Win+Ctrl+Shift+X adds or removes the focused app, Win+Ctrl+X shows it on stream for now.") : I18n.t("Окна отмеченных программ в эфире закрыты плашкой «Privacy ON» (без неё в OBS — чёрным), у тебя — как обычно. Win+Ctrl+Shift+X — добавить или убрать программу в фокусе, Win+Ctrl+X — показать её в эфире на время.", "The ticked apps' windows get a «Privacy ON» plate on stream (black without it in OBS) and look as usual to you. Win+Ctrl+Shift+X adds or removes the focused app, Win+Ctrl+X shows it on stream for now.")
        }
        CatRepeat {
            model: Privacy.apps
            delegate: Component {
                CatCustom {
                    id: hiddenApp
                    required property var modelData
                    label: modelData.name
                    hint: modelData.id
                    CatBox {
                        // a Flow: in a narrow card the look and the buttons wrap below the toggle
                        Flow {
                            id: hiddenFlow
                            width: parent.width
                            spacing: Theme.u * 3
                            Row {
                                spacing: Theme.u * 3
                                AppIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    appId: hiddenApp.modelData.id
                                    size: Theme.u * (Theme.mosaic ? 12 : 8)
                                }
                                PxToggle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    checked: hiddenApp.modelData.on
                                    onToggled: c => Privacy.app(c ? "add" : "remove", hiddenApp.modelData.id)
                                }
                            }
                            // its own look: "" — as every app
                            PxCombo {
                                visible: Privacy.nativeLook && hiddenApp.modelData.on
                                width: Math.min(Theme.u * 100, hiddenFlow.width)
                                readonly property var own: Privacy.appLook(hiddenApp.modelData.id)
                                model: [{
                                        "label": I18n.t("Как у всех", "As the rest"),
                                        "value": ""
                                    }].concat(Privacy.looks.map(l => ({
                                                "label": Privacy.lookName(l),
                                                "value": l
                                            })))
                                currentValue: own ? own.look : ""
                                onActivated: v => {
                                    if (v === "image" && !(own && own.image))
                                        Privacy.pickImage(hiddenApp.modelData.id);
                                    else
                                        Privacy.setAppLook(hiddenApp.modelData.id, v);
                                }
                            }
                            PxButton {
                                visible: Privacy.nativeLook && hiddenApp.modelData.on && !!Privacy.appLook(hiddenApp.modelData.id) && Privacy.appLook(hiddenApp.modelData.id).look === "image"
                                compact: true
                                icon: "image"
                                enabled: !Privacy.picking
                                text: I18n.t("Картинка…", "Picture…")
                                onClicked: Privacy.pickImage(hiddenApp.modelData.id)
                            }
                            // on stream for now, until pressed again (Mod+Ctrl+X for the focused window)
                            PxButton {
                                visible: Privacy.on && hiddenApp.modelData.on
                                compact: true
                                accent: Privacy.isShown(hiddenApp.modelData.id)
                                icon: "eye"
                                text: Privacy.isShown(hiddenApp.modelData.id) ? I18n.t("Скрыть снова", "Hide again") : I18n.t("Показать сейчас", "Show now")
                                onClicked: Privacy.show("toggle", hiddenApp.modelData.id)
                            }
                            PxButton {
                                compact: true
                                icon: "trash"
                                text: I18n.t("Убрать", "Remove")
                                onClicked: Privacy.app("forget", hiddenApp.modelData.id)
                            }
                        }
                    }
                }
            }
        }
        CatCustom {
            present: Privacy.candidates.length > 0
            label: I18n.t("Открыто сейчас", "Open right now")
            hint: I18n.t("нажми на программу, чтобы скрывать и её", "Pick an app to hide it too")
            CatBox {
                Flow {
                    width: parent.width
                    spacing: Theme.u * 2
                    Repeater {
                        model: Privacy.candidates
                        PxButton {
                            required property var modelData
                            compact: true
                            icon: "plus"
                            text: modelData.name
                            onClicked: Privacy.app("add", modelData.id)
                        }
                    }
                }
            }
        }
        CatCustom {
            label: I18n.t("Другая программа", "Another app")
            hint: I18n.t("если её нет среди открытых: имя программы, как его знает система", "If it isn't open: the app's name as the system knows it")
            CatBox {
                Flow {
                    width: parent.width
                    spacing: Theme.u * 3
                    PxField {
                        id: privacyId
                        width: Math.min(Theme.u * 60, parent.width)
                        placeholder: "org.example.App"
                        kind: "mono"
                        input.onAccepted: privacyAdd.clicked()
                    }
                    PxButton {
                        id: privacyAdd
                        compact: true
                        icon: "plus"
                        text: I18n.t("Добавить", "Add")
                        onClicked: {
                            const id = privacyId.text.trim();
                            if (id === "")
                                return;
                            Privacy.app("add", id);
                            privacyId.text = "";
                        }
                    }
                }
            }
        }
    }
    CatGroup {
        name: "glitter"
        title: I18n.t("Блёстки", "Glitter")
        advanced: true
        icon: "sparkle"
        CatToggle {
            label: I18n.t("Шлейф за курсором", "Sparkle trail")
            hint: I18n.t("видно, пока курсор над рабочим столом (над окнами он чужой — там блестит сам курсор)", "Shows while the pointer is over the desktop; over windows only the glitter cursor sparkles")
            checked: Config.desktop.sparkles
            onToggled: c => Config.desktop.sparkles = c
        }
        CatCustom {
            present: Config.desktop.sparkles && page.screenNames.length > 1
            label: I18n.t("На экранах", "On screens")
            hint: I18n.t("ничего не выбрано — на всех; например, убери стримовый", "Nothing picked means all; e.g. leave out the streaming one")
            CatBox {
                Flow {
                    width: parent.width
                    spacing: Theme.u * 2
                    Repeater {
                        model: page.screenNames
                        PxButton {
                            required property string modelData
                            compact: true
                            checkable: true
                            checked: (Config.desktop.sparkleScreens || []).includes(modelData)
                            text: modelData
                            onClicked: Config.desktop.sparkleScreens = page.toggleIn(Config.desktop.sparkleScreens, modelData, checked)
                        }
                    }
                }
            }
        }
        CatButton {
            label: I18n.t("Блестящий курсор", "Glitter cursor")
            hint: Cursors.theme === "MephistoOS-Glitter" ? I18n.t("уже включён", "In use") : I18n.t("MephistoOS Pixel с мерцающими искорками, во всех программах", "MephistoOS Pixel with twinkling sparks, in every app")
            enabled: !Cursors.busy && Cursors.theme !== "MephistoOS-Glitter"
            icon: "cursor"
            text: Cursors.busy ? I18n.t("Ставлю…", "Installing…") : I18n.t("Поставить", "Use it")
            onClicked: Cursors.install("glitter", true)
        }
    }
    CatGroup {
        name: "loading-screen"
        title: I18n.t("Загрузочный экран", "Loading screen")
        advanced: true
        icon: "monitor"
        CatToggle {
            label: I18n.t("При входе в систему", "On login")
            hint: I18n.t("У каждой темы свой. Один раз за вход, щелчок — пропустить.", "Each theme has its own. Once per login, a click skips it.")
            checked: Config.boot.screen
            onToggled: c => Config.boot.screen = c
        }
        CatToggle {
            present: Config.boot.screen
            label: I18n.t("Здороваться", "Greet me")
            hint: I18n.t("Приветствие по времени суток с твоим именем и ближайшее напоминание на сегодня.", "A greeting for the hour with your name, and today's nearest reminder.")
            checked: Config.boot.greeting
            onToggled: c => Config.boot.greeting = c
        }
        CatCustom {
            present: Config.boot.screen && page.screenNames.length > 1
            label: I18n.t("На экранах", "On screens")
            hint: I18n.t("ничего не выбрано — на всех", "Nothing picked means all")
            CatBox {
                Flow {
                    width: parent.width
                    spacing: Theme.u * 2
                    Repeater {
                        model: page.screenNames
                        PxButton {
                            required property string modelData
                            compact: true
                            checkable: true
                            checked: (Config.boot.screens || []).includes(modelData)
                            text: modelData
                            onClicked: Config.boot.screens = page.toggleIn(Config.boot.screens, modelData, checked)
                        }
                    }
                }
            }
        }
        CatButton {
            icon: "play"
            text: I18n.t("Показать сейчас", "Show it now")
            onClicked: {
                page.nav.settingsOpen = false;
                Shell.bootOpen = true;
            }
        }
    }
    CatGroup {
        name: "sounds"
        title: I18n.t("Звуки", "Sounds")
        icon: "speaker"
        // the sounds are set in one place: System sounds
        CatLink {
            label: I18n.t("Звуки MephistoOS", "MephistoOS sounds")
            hint: I18n.t("включить, набор, громкость, каждый звук отдельно", "on or off, the pack, the volume, every sound on its own")
            page: "sfx"
        }
    }
}
