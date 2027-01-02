pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.services
import qs.widgets

// The game panel (Mod+G): at the top of the screen over the game, never by itself. Left and
// Right pick a button, Enter presses it, Up and Down are the game's volume, Esc closes.
Scope {
    Linger {
        id: keep
        when: GamePanel.open
        ms: 20000
    }
    LazyLoader {
        active: keep.alive

        PanelWindow {
            id: win
            readonly property int u: Theme.u
            readonly property var stats: GamePanel.stats
            property int cursor: -1
            property bool warned: false         // the anti-cheat warning was read
            property bool told: false           // «Show frames» was pressed
            property double now: Date.now()

            readonly property var actions: [
                {
                    "text": I18n.t("Снимок", "Screenshot"),
                    "icon": "camera",
                    "on": false,
                    "run": () => GamePanel.shot()
                },
                {
                    "text": Capture.recording ? I18n.t("Стоп ", "Stop ") + clock(Capture.recElapsed(now)) : I18n.t("Запись", "Record"),
                    "icon": Capture.recording ? "pause" : "play",
                    "on": Capture.recording,
                    "run": () => GamePanel.record()
                },
                {
                    "text": I18n.t("Тихо", "Quiet"),
                    "icon": Config.notifications.dnd ? "bellOff" : "bell",
                    "on": Config.notifications.dnd,
                    "run": () => GamePanel.quiet()
                }
            ].concat(GamePanel.win ? [
                {
                    "text": GamePanel.game ? I18n.t("Это не игра", "Not a game") : I18n.t("Это игра", "This is a game"),
                    "icon": "gamepad",
                    "on": false,
                    "run": () => GamePanel.choose()
                }
            ] : [])

            function clock(ms) {
                const s = Math.floor(ms / 1000);
                return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
            }
            function played() {
                const m = Math.floor((now - GamePanel.since) / 60000);
                return m < 1 ? I18n.t("меньше минуты", "less than a minute") : m < 60 ? m + I18n.t(" мин", " min") : Math.floor(m / 60) + I18n.t(" ч ", " h ") + m % 60 + I18n.t(" мин", " min");
            }

            screen: Shell.screenByName(GamePanel.screenName) || Shell.focusedScreen
            visible: GamePanel.open
            onVisibleChanged: if (visible) {
                cursor = -1;
                warned = false;
                told = false;
                now = Date.now();
                keys.forceActiveFocus();
                showAnim.restart();
            }
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.namespace: "mephistoos-gamepanel"
            WlrLayershell.layer: WlrLayer.Overlay
            // takes input: the game must not get the clicks meant for the panel; Esc or a click outside closes it
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            RightClickGuard {}
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: GamePanel.close()
            }
            Timer {
                interval: 1000
                repeat: true
                running: win.visible
                onTriggered: win.now = Date.now()
            }
            ParallelAnimation {
                id: showAnim
                NumberAnimation {
                    target: sheet
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Motion.ms(120)
                }
                NumberAnimation {
                    target: slide
                    property: "y"
                    from: -win.u * 8
                    to: 0
                    duration: Motion.ms(160)
                    easing.type: Easing.OutCubic
                }
            }
            Item {
                id: keys
                focus: true
                Keys.onEscapePressed: GamePanel.close()
                Keys.onLeftPressed: win.cursor = (Math.max(0, win.cursor) + win.actions.length - 1) % win.actions.length
                Keys.onRightPressed: win.cursor = (win.cursor + 1) % win.actions.length
                Keys.onUpPressed: GamePanel.setVolume(GamePanel.sound, GamePanel.volumeOf(GamePanel.sound) + 0.05)
                Keys.onDownPressed: GamePanel.setVolume(GamePanel.sound, GamePanel.volumeOf(GamePanel.sound) - 0.05)
                Keys.onReturnPressed: if (win.cursor >= 0)
                    win.actions[win.cursor].run()
                Keys.onEnterPressed: if (win.cursor >= 0)
                    win.actions[win.cursor].run()
            }

            PxBox {
                id: sheet
                readonly property bool smooth: Theme.smooth
                readonly property bool plated: Theme.plates !== ""
                anchors.horizontalCenter: parent.horizontalCenter
                y: win.u * 14
                width: Math.min(parent.width - win.u * 16, win.u * 250)
                height: col.implicitHeight + win.u * 14
                color: plated || smooth ? Qt.rgba(0, 0, 0, 0) : Theme.face
                flat: plated || smooth
                outline: !plated && !smooth
                shadow: !smooth
                transform: Translate {
                    id: slide
                }
                GlassPlate {
                    visible: sheet.smooth
                    anchors.fill: parent
                    radius: Theme.mosaic ? Theme.radius : 20
                    aurora: Theme.mosaic ? 0 : 1
                    // over a game there is no blur behind it
                    fill: Qt.rgba(Theme.panel.r, Theme.panel.g, Theme.panel.b, 0.96)
                    rim: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, 0.16)
                }
                SkinFrame {
                    visible: sheet.plated
                    anchors.fill: parent
                }
                MouseArea {
                    anchors.fill: parent
                }

                Column {
                    id: col
                    anchors {
                        left: parent.left
                        right: parent.right
                        top: parent.top
                        margins: win.u * 7
                    }
                    spacing: win.u * 5

                    // whose panel it is
                    Item {
                        width: parent.width
                        height: Math.max(name.implicitHeight, time.implicitHeight)
                        PxText {
                            id: name
                            anchors.left: parent.left
                            anchors.right: time.left
                            anchors.rightMargin: win.u * 4
                            anchors.verticalCenter: parent.verticalCenter
                            kind: "title"
                            font.bold: true
                            elide: Text.ElideRight
                            textFormat: Text.PlainText
                            text: GamePanel.title || I18n.t("Игровая панель", "Game panel")
                        }
                        PxText {
                            id: time
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            dim: true
                            text: GamePanel.game && GamePanel.since ? win.played() : Qt.formatTime(new Date(win.now), "HH:mm")
                        }
                    }

                    // the numbers
                    Item {
                        width: parent.width
                        height: Math.max(fps.implicitHeight, sensors.implicitHeight, win.u * 16)
                        Row {
                            id: frames
                            visible: GamePanel.game && win.stats.fps !== undefined
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: win.u * 3
                            PxText {
                                id: fps
                                kind: "big"
                                font.bold: true
                                text: win.stats.fps || ""
                            }
                            PxText {
                                anchors.baseline: fps.baseline
                                text: I18n.t("кадров/с", "fps")
                            }
                            PxText {
                                anchors.baseline: fps.baseline
                                dim: true
                                text: I18n.t("просадки до ", "drops to ") + (win.stats.low || "")
                            }
                        }
                        PxButton {
                            visible: GamePanel.game && !win.stats.hud && !GamePanel.framesReady && !win.told && !(GameTune.busy && GamePanel.steamId)
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            compact: true
                            text: win.warned ? I18n.t("Всё равно включить", "Turn on anyway") : I18n.t("Показывать кадры", "Show frames")
                            onClicked: {
                                if (GamePanel.antiCheat.length && !win.warned) {
                                    win.warned = true;
                                    return;
                                }
                                win.told = true;
                                GamePanel.turnFramesOn();
                            }
                        }
                        Row {
                            id: sensors
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: win.u * 7
                            Repeater {
                                model: [["CPU", win.stats.cpu], ["GPU", win.stats.gpu]].filter(x => typeof x[1] === "number")
                                PxText {
                                    required property var modelData
                                    color: modelData[1] >= 90 ? Theme.danger : Theme.text
                                    text: modelData[0] + " " + modelData[1] + "°"
                                }
                            }
                            PxText {
                                visible: Power.hasBattery
                                color: Power.discharging && Power.percent <= 15 ? Theme.danger : Theme.text
                                text: I18n.t("Заряд ", "Battery ") + Power.percent + "%"
                            }
                        }
                    }
                    PxText {
                        visible: text !== ""
                        width: parent.width
                        wrapMode: Text.Wrap
                        dim: true
                        text: {
                            if (!GamePanel.game || win.stats.hud)
                                return "";
                            if (GameTune.error && win.told)
                                return GameTune.error;
                            if (GamePanel.tuned && GamePanel.tuned.pending)
                                return I18n.t("Закрой игру и Steam: тогда счётчик запишется и заработает со следующего запуска.", "Close the game and Steam: then the counter is saved and works from the next start.");
                            if (GamePanel.framesReady)
                                return I18n.t("Кадры появятся после перезапуска игры.", "The frames show after the game is restarted.");
                            if (win.warned && !win.told)
                                return I18n.t("В этой игре античит: ", "This game has anti-cheat: ") + GamePanel.antiCheat.join(", ") + I18n.t(". Кадры считает MangoHud внутри игры. Обычно это безопасно, но обещать нельзя.", ". The frames are counted by MangoHud inside the game. It is usually safe, but there is no promise.");
                            if (win.told && !GamePanel.steamId)
                                return I18n.t("Строка скопирована. Вставь её в параметры запуска этой игры в Heroic, Faugus или Lutris и перезапусти игру.", "The line is copied. Paste it into this game's launch options in Heroic, Faugus or Lutris and restart the game.");
                            return "";
                        }
                    }

                    // the volumes: only what sounds now
                    Repeater {
                        model: [
                            {
                                "label": I18n.t("Игра", "Game"),
                                "voice": false
                            },
                            {
                                "label": I18n.t("Голос", "Voice"),
                                "voice": true
                            }
                        ]
                        Row {
                            id: vol
                            required property var modelData
                            readonly property var nodes: modelData.voice ? GamePanel.voice : GamePanel.sound
                            visible: nodes.length > 0
                            width: col.width
                            spacing: win.u * 4
                            PxText {
                                id: volName
                                width: win.u * 28
                                anchors.verticalCenter: parent.verticalCenter
                                text: vol.modelData.label
                            }
                            PxSlider {
                                width: parent.width - volName.width - parent.spacing
                                anchors.verticalCenter: parent.verticalCenter
                                from: 0
                                to: 100
                                suffix: "%"
                                value: Math.round(GamePanel.volumeOf(vol.nodes) * 100)
                                onMoved: v => GamePanel.setVolume(vol.nodes, v / 100)
                            }
                        }
                    }

                    Flow {
                        width: parent.width
                        spacing: win.u * 3
                        Repeater {
                            model: win.actions.length
                            PxButton {
                                required property int index
                                readonly property var act: win.actions[index] || ({})
                                text: act.text || ""
                                icon: act.icon || ""
                                checked: !!act.on
                                accent: win.cursor === index
                                onClicked: act.run()
                            }
                        }
                    }
                    PxText {
                        visible: !Capture.canReplay
                        width: parent.width
                        wrapMode: Text.Wrap
                        kind: "tiny"
                        dim: true
                        text: I18n.t("Запись сейчас сильно снижает кадры. С программой gpu-screen-recorder почти не снижает.", "Recording costs many frames now. With gpu-screen-recorder it costs almost none.")
                    }
                }
            }
        }
    }
}
