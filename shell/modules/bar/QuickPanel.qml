pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// Compact Quick Settings control center from the taskbar:
// hero toggles, volume/brightness sliders, power & Pomodoro focus, modes, and Umbriel GPU FX.
BarPopup {
    id: root

    readonly property int gap: Theme.u * 2
    readonly property int cardPad: Theme.u * 4
    readonly property int btnH: Theme.u * 13
    readonly property int heroH: Theme.u * 15
    readonly property int smallIcon: Math.max(1, Theme.u - 1)
    readonly property color cardBg: Theme.dark ? Theme.mix(Theme.sunken, Theme.face, 0.28) : Theme.mix(Theme.face, Theme.bg, 0.16)
    readonly property color dividerColor: Qt.alpha(Theme.edge, Theme.dark ? 0.45 : 0.25)
    readonly property bool cozyCards: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && Theme.dark

    title: I18n.exe(I18n.t("быстро", "quick"))
    icon: "sparkle"
    contentWidth: Theme.u * 188
    contentHeight: col.implicitHeight
    onVisibleChanged: if (visible)
        ScreenTime.refresh()

    Column {
        id: col
        width: parent.width
        spacing: Theme.u * 4

        // ---- Hero Quick Toggles (3 equal tiles) ----
        Row {
            id: heroRow
            width: parent.width
            spacing: root.gap

            readonly property real tileW: Math.floor((width - spacing * 2) / 3)

            PxButton {
                width: heroRow.tileW
                height: root.heroH
                compact: true
                hpad: Theme.u * 3
                icon: "bell"
                iconPixel: root.smallIcon
                checked: Config.notifications.dnd
                text: I18n.t("Тишина", "DND")
                onClicked: Config.notifications.dnd = !Config.notifications.dnd
            }
            PxButton {
                width: heroRow.tileW
                height: root.heroH
                compact: true
                hpad: Theme.u * 3
                icon: "moon"
                iconPixel: root.smallIcon
                checked: Config.umbriel.autoNight
                text: I18n.t("Авто-ночь", "Auto Night")
                onClicked: {
                    Config.umbriel.autoNight = !Config.umbriel.autoNight;
                    Niri.syncAutoNight();
                }
            }
            PxButton {
                width: heroRow.width - heroRow.tileW * 2 - heroRow.spacing * 2
                height: root.heroH
                compact: true
                hpad: Theme.u * 3
                icon: "window"
                iconPixel: root.smallIcon
                text: I18n.t("Наборы", "Layouts")
                onClicked: {
                    PopupManager.close(root);
                    ProjectsHub.show();
                }
            }
        }

        // ---- Card 1: Audio & Brightness Sliders ----
        PxBox {
            width: parent.width
            height: slidersCol.implicitHeight + root.cardPad * 2 + inset * 2
            flat: true
            outline: !root.cozyCards
            edgeColor: Theme.edge
            color: root.cardBg
            BorderImage {
                visible: root.cozyCards
                anchors.fill: parent
                source: visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
                horizontalTileMode: BorderImage.Stretch
                verticalTileMode: BorderImage.Stretch
                smooth: false
                asynchronous: true
                border {
                    left: 6
                    right: 6
                    top: 6
                    bottom: 6
                }
            }
            Rectangle {
                visible: !root.cozyCards
                color: Qt.rgba(0, 0, 0, 0)
                border.width: 1
                border.color: Qt.alpha(Theme.hi, 0.28)
                anchors {
                    fill: parent
                    margins: 1
                }
            }

            Column {
                id: slidersCol
                x: root.cardPad
                y: root.cardPad
                width: parent.width - root.cardPad * 2
                spacing: Theme.u * 4

                // Volume
                Column {
                    width: parent.width
                    spacing: Theme.u * 2

                    Item {
                        width: parent.width
                        height: volLbl.implicitHeight
                        PxText {
                            id: volLbl
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Громкость", "Volume")
                        }
                        PxText {
                            anchors.right: parent.right
                            kind: "tiny"
                            color: Audio.muted ? Theme.textDim : Theme.accent
                            font.bold: true
                            text: Audio.muted ? I18n.t("Выкл", "Muted") : Math.round(Audio.volume * 100) + "%"
                        }
                    }

                    Row {
                        width: parent.width
                        height: root.btnH
                        spacing: Theme.u * 3

                        PxButton {
                            width: root.btnH
                            height: root.btnH
                            compact: true
                            hpad: 0
                            iconPixel: root.smallIcon
                            checked: Audio.muted
                            icon: root.cozyCards ? "" : (Audio.muted ? "speakerMute" : "speaker")
                            onClicked: Audio.toggleMute()
                            Image {
                                visible: root.cozyCards
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                source: visible ? Qt.resolvedUrl("../../assets/classic/" + (Audio.muted ? "osd_mute.png" : "osd_volume.png")) : ""
                                sourceSize: Qt.size(24, 24)
                                smooth: false
                                mipmap: false
                            }
                        }
                        PxSlider {
                            width: parent.width - root.btnH - parent.spacing
                            anchors.verticalCenter: parent.verticalCenter
                            from: 0
                            to: 1.5
                            value: Audio.volume
                            showValue: false
                            onMoved: v => Audio.setVolume(v)
                        }
                    }
                }

                Rectangle {
                    visible: Backlight.available
                    width: parent.width
                    height: 1
                    color: root.dividerColor
                }

                // Brightness
                Column {
                    visible: Backlight.available
                    width: parent.width
                    spacing: Theme.u * 2

                    Item {
                        width: parent.width
                        height: briLbl.implicitHeight
                        PxText {
                            id: briLbl
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Яркость экрана", "Brightness")
                        }
                        PxText {
                            anchors.right: parent.right
                            kind: "tiny"
                            color: Theme.accent
                            font.bold: true
                            text: Math.round(Backlight.level * 100) + "%"
                        }
                    }

                    Row {
                        width: parent.width
                        height: root.btnH
                        spacing: Theme.u * 3

                        PxButton {
                            width: root.btnH
                            height: root.btnH
                            compact: true
                            hpad: 0
                            iconPixel: root.smallIcon
                            icon: root.cozyCards ? "" : "sun"
                            onClicked: Backlight.set(Backlight.level > 0.65 ? 0.45 : 1.0)
                            Image {
                                visible: root.cozyCards
                                anchors.centerIn: parent
                                width: 24
                                height: 24
                                source: visible ? Qt.resolvedUrl("../../assets/classic/osd_bright.png") : ""
                                sourceSize: Qt.size(24, 24)
                                smooth: false
                                mipmap: false
                            }
                        }
                        PxSlider {
                            width: parent.width - root.btnH - parent.spacing
                            anchors.verticalCenter: parent.verticalCenter
                            from: 0.05
                            to: 1.0
                            value: Backlight.level
                            showValue: false
                            onMoved: v => Backlight.set(v)
                        }
                    }
                }
            }
        }

        // ---- Card 2: Power Profile & Focus Pomodoro ----
        PxBox {
            width: parent.width
            height: sysCol.implicitHeight + root.cardPad * 2 + inset * 2
            flat: true
            outline: !root.cozyCards
            edgeColor: Theme.edge
            color: root.cardBg
            BorderImage {
                visible: root.cozyCards
                anchors.fill: parent
                source: visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
                horizontalTileMode: BorderImage.Stretch
                verticalTileMode: BorderImage.Stretch
                smooth: false
                asynchronous: true
                border {
                    left: 6
                    right: 6
                    top: 6
                    bottom: 6
                }
            }
            Rectangle {
                visible: !root.cozyCards
                color: Qt.rgba(0, 0, 0, 0)
                border.width: 1
                border.color: Qt.alpha(Theme.hi, 0.28)
                anchors {
                    fill: parent
                    margins: 1
                }
            }

            Column {
                id: sysCol
                x: root.cardPad
                y: root.cardPad
                width: parent.width - root.cardPad * 2
                spacing: Theme.u * 4

                // Power profile
                Column {
                    visible: Power.profilesAvailable
                    width: parent.width
                    spacing: Theme.u * 2

                    PxText {
                        kind: "tiny"
                        dim: true
                        text: I18n.t("Питание", "Power")
                    }
                    Row {
                        id: powerRow
                        width: parent.width
                        spacing: root.gap
                        readonly property real cellW: Math.floor((width - spacing * 2) / 3)

                        PxButton {
                            width: powerRow.cellW
                            height: root.btnH
                            compact: true
                            checked: Power.profile === "power-saver"
                            text: I18n.t("Эко", "Eco")
                            onClicked: Power.setProfile("power-saver")
                        }
                        PxButton {
                            width: powerRow.cellW
                            height: root.btnH
                            compact: true
                            checked: Power.profile === "balanced"
                            text: I18n.t("Баланс", "Balanced")
                            onClicked: Power.setProfile("balanced")
                        }
                        PxButton {
                            width: powerRow.width - powerRow.cellW * 2 - powerRow.spacing * 2
                            height: root.btnH
                            compact: true
                            checked: Power.profile === "performance"
                            text: I18n.t("Макс", "Perf")
                            onClicked: Power.setProfile("performance")
                        }
                    }
                }

                Rectangle {
                    visible: Power.profilesAvailable
                    width: parent.width
                    height: 1
                    color: root.dividerColor
                }

                // Focus Pomodoro
                Column {
                    width: parent.width
                    spacing: Theme.u * 2

                    Item {
                        width: parent.width
                        height: focusLbl.implicitHeight
                        PxText {
                            id: focusLbl
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Фокус-таймер", "Focus Timer")
                        }
                        PxText {
                            anchors.right: parent.right
                            kind: "tiny"
                            color: Timers.focusActive ? Theme.accent : Theme.textDim
                            font.bold: Timers.focusActive
                            text: Timers.focusActive
                                ? I18n.t("активен в Halo", "active in Halo")
                                : I18n.t("Помодоро + Тишина", "Pomodoro + DND")
                        }
                    }

                    Row {
                        id: focusRow
                        width: parent.width
                        spacing: root.gap
                        readonly property int cols: Timers.focusActive ? 3 : 2
                        readonly property real cellW: Math.floor((width - spacing * (cols - 1)) / cols)

                        PxButton {
                            width: focusRow.cellW
                            height: root.btnH
                            compact: true
                            checked: Timers.focusActive
                            text: "25 / 5"
                            onClicked: Timers.startFocus(25, 5)
                        }
                        PxButton {
                            width: Timers.focusActive ? focusRow.cellW : focusRow.width - focusRow.cellW - focusRow.spacing
                            height: root.btnH
                            compact: true
                            text: "50 / 10"
                            onClicked: Timers.startFocus(50, 10)
                        }
                        PxButton {
                            visible: Timers.focusActive
                            width: focusRow.width - focusRow.cellW * 2 - focusRow.spacing * 2
                            height: root.btnH
                            compact: true
                            danger: true
                            text: I18n.t("Стоп", "Stop")
                            onClicked: Timers.stopFocus()
                        }
                    }

                    Row {
                        id: ambientRow
                        width: parent.width
                        spacing: root.gap
                        readonly property real cellW: Math.floor((width - spacing * 2) / 3)

                        PxButton {
                            width: ambientRow.cellW
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Timers.focusAmbient === "rain"
                            text: I18n.t("Дождь", "Rain")
                            onClicked: Timers.setAmbient("rain")
                        }
                        PxButton {
                            width: ambientRow.cellW
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Timers.focusAmbient === "fire"
                            text: I18n.t("Камин", "Fire")
                            onClicked: Timers.setAmbient("fire")
                        }
                        PxButton {
                            width: ambientRow.width - ambientRow.cellW * 2 - ambientRow.spacing * 2
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Timers.focusAmbient === "brown"
                            text: I18n.t("Шум", "Noise")
                            onClicked: Timers.setAmbient("brown")
                        }
                    }
                }
            }
        }

        // ---- Card 3: Modes & Umbriel GPU FX ----
        PxBox {
            width: parent.width
            height: fxCol.implicitHeight + root.cardPad * 2 + inset * 2
            flat: true
            outline: !root.cozyCards
            edgeColor: Theme.edge
            color: root.cardBg
            BorderImage {
                visible: root.cozyCards
                anchors.fill: parent
                source: visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
                horizontalTileMode: BorderImage.Stretch
                verticalTileMode: BorderImage.Stretch
                smooth: false
                asynchronous: true
                border {
                    left: 6
                    right: 6
                    top: 6
                    bottom: 6
                }
            }
            Rectangle {
                visible: !root.cozyCards
                color: Qt.rgba(0, 0, 0, 0)
                border.width: 1
                border.color: Qt.alpha(Theme.hi, 0.28)
                anchors {
                    fill: parent
                    margins: 1
                }
            }

            Column {
                id: fxCol
                x: root.cardPad
                y: root.cardPad
                width: parent.width - root.cardPad * 2
                spacing: Theme.u * 4

                // 1-Click Modes
                Column {
                    width: parent.width
                    spacing: Theme.u * 2

                    PxText {
                        kind: "tiny"
                        dim: true
                        text: I18n.t("Режимы", "Modes")
                    }
                    Row {
                        id: modesRow
                        width: parent.width
                        spacing: root.gap
                        readonly property real cellW: Math.floor((width - spacing * 4) / 5)

                        PxButton {
                            width: modesRow.cellW
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Modes.activeId === "work"
                            text: I18n.t("Работа", "Work")
                            onClicked: Modes.apply("work")
                        }
                        PxButton {
                            width: modesRow.cellW
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Modes.activeId === "code"
                            text: I18n.t("Код", "Code")
                            onClicked: Modes.apply("code")
                        }
                        PxButton {
                            width: modesRow.cellW
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Modes.activeId === "night"
                            text: I18n.t("Ночь", "Night")
                            onClicked: Modes.apply("night")
                        }
                        PxButton {
                            width: modesRow.cellW
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Modes.activeId === "cinema"
                            text: I18n.t("Кино", "Cinema")
                            onClicked: Modes.apply("cinema")
                        }
                        PxButton {
                            width: modesRow.width - modesRow.cellW * 4 - modesRow.spacing * 4
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Modes.activeId === "stream"
                            text: I18n.t("Стрим", "Stream")
                            onClicked: Modes.apply("stream")
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: root.dividerColor
                }

                // GPU Screen Filter
                Column {
                    width: parent.width
                    spacing: Theme.u * 2

                    Item {
                        width: parent.width
                        height: scrLbl.implicitHeight
                        PxText {
                            id: scrLbl
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Экран", "Screen")
                        }
                        PxText {
                            anchors.right: parent.right
                            kind: "tiny"
                            dim: true
                            text: "GPU · 0% CPU"
                        }
                    }

                    Row {
                        id: screenRow
                        width: parent.width
                        spacing: root.gap
                        readonly property real cellW: Math.floor((width - spacing * 3) / 4)

                        PxButton {
                            width: screenRow.cellW
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Niri.activeScreenEffect === ""
                            text: I18n.t("Обычный", "Off")
                            onClicked: Niri.effectScreenReset()
                        }
                        PxButton {
                            width: screenRow.cellW
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Niri.activeScreenEffect === "mephisto_night"
                            text: I18n.t("Ночь", "Night")
                            onClicked: Niri.effectScreenSet("mephisto_night")
                        }
                        PxButton {
                            width: screenRow.cellW
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Niri.activeScreenEffect === "mephisto_cinema"
                            text: I18n.t("Кино", "Cinema")
                            onClicked: Niri.effectScreenSet("mephisto_cinema")
                        }
                        PxButton {
                            width: screenRow.width - screenRow.cellW * 3 - screenRow.spacing * 3
                            height: root.btnH
                            compact: true
                            hpad: Theme.u * 2
                            checked: Niri.activeScreenEffect === "mephisto_crt"
                            text: "CRT"
                            onClicked: Niri.effectScreenSet("mephisto_crt")
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: root.dividerColor
                }

                // Border Glow (left) + Blur (right) — cleanly separated
                Row {
                    id: splitRow
                    width: parent.width
                    spacing: Theme.u * 4
                    readonly property real leftW: Math.floor((width - spacing) * 0.42)
                    readonly property real rightW: width - spacing - leftW

                    Column {
                        width: splitRow.leftW
                        spacing: Theme.u * 2

                        PxText {
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Рамка", "Border")
                        }
                        Row {
                            id: borderRow
                            width: parent.width
                            spacing: root.gap
                            readonly property real cellW: Math.floor((width - spacing) / 2)

                            PxButton {
                                width: borderRow.cellW
                                height: root.btnH
                                compact: true
                                hpad: Theme.u * 2
                                checked: Niri.activeBorderEffect === "mephisto_border"
                                text: "Glow"
                                onClicked: Niri.activeBorderEffect === "mephisto_border" ? Niri.effectBorderReset() : Niri.effectBorderSet("mephisto_border")
                            }
                            PxButton {
                                width: borderRow.width - borderRow.cellW - borderRow.spacing
                                height: root.btnH
                                compact: true
                                hpad: Theme.u * 2
                                checked: Niri.activeBorderEffect === "mephisto_border_pulse"
                                text: I18n.t("Пульс", "Pulse")
                                onClicked: Niri.activeBorderEffect === "mephisto_border_pulse" ? Niri.effectBorderReset() : Niri.effectBorderSet("mephisto_border_pulse")
                            }
                        }
                    }

                    Column {
                        width: splitRow.rightW
                        spacing: Theme.u * 2

                        PxText {
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Размытие", "Blur")
                        }
                        Row {
                            id: blurRow
                            width: parent.width
                            spacing: root.gap
                            readonly property real cellW: Math.floor((width - spacing * 2) / 3)

                            PxButton {
                                width: blurRow.cellW
                                height: root.btnH
                                compact: true
                                hpad: Theme.u * 2
                                checked: Niri.activeBlurPreset === "off"
                                text: I18n.t("Выкл", "Off")
                                onClicked: Niri.setBlurPreset("off")
                            }
                            PxButton {
                                width: blurRow.cellW
                                height: root.btnH
                                compact: true
                                hpad: Theme.u * 2
                                checked: Niri.activeBlurPreset === "standard"
                                text: I18n.t("Норм", "Std")
                                onClicked: Niri.setBlurPreset("standard")
                            }
                            PxButton {
                                width: blurRow.width - blurRow.cellW * 2 - blurRow.spacing * 2
                                height: root.btnH
                                compact: true
                                hpad: Theme.u * 2
                                checked: Niri.activeBlurPreset === "strong"
                                text: I18n.t("Макс", "Max")
                                onClicked: Niri.setBlurPreset("strong")
                            }
                        }
                    }
                }
            }
        }

        // ---- ScreenTime & Tools Strip ----
        Item {
            visible: ScreenTime.todaySummary !== ""
            width: parent.width
            height: stLbl.implicitHeight
            PxText {
                id: stLbl
                kind: "tiny"
                dim: true
                text: I18n.t("Сегодня за ПК", "Screen time")
            }
            PxText {
                anchors.right: parent.right
                kind: "tiny"
                color: Theme.accent
                font.bold: true
                text: ScreenTime.todaySummary
            }
        }

        // ---- Footer ----
        Row {
            id: footerRow
            width: parent.width
            spacing: root.gap
            readonly property real mainW: Math.floor((width - spacing * 3) * 0.34)
            readonly property real sideW: Math.floor((width - spacing * 3 - mainW) / 3)

            PxButton {
                width: footerRow.mainW
                height: root.btnH
                compact: true
                hpad: Theme.u * 2
                iconPixel: root.smallIcon
                icon: "gear"
                text: I18n.t("Настройки", "Settings")
                onClicked: {
                    PopupManager.close(root);
                    Shell.openSettings("windows");
                }
            }
            PxButton {
                width: footerRow.sideW
                height: root.btnH
                compact: true
                hpad: Theme.u * 2
                text: I18n.t("Хоткеи", "Keys")
                onClicked: {
                    PopupManager.close(root);
                    KeySheet.toggle();
                }
            }
            PxButton {
                width: footerRow.sideW
                height: root.btnH
                compact: true
                hpad: Theme.u * 2
                checked: KeyCast.on
                text: "KeyCast"
                onClicked: KeyCast.toggle()
            }
            PxButton {
                width: footerRow.width - footerRow.mainW - footerRow.sideW * 2 - footerRow.spacing * 3
                height: root.btnH
                compact: true
                hpad: Theme.u * 2
                text: I18n.t("Сброс FX", "Reset FX")
                onClicked: Niri.resetRuntimeConfig()
            }
        }
    }
}
