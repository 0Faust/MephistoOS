pragma ComponentBehavior: Bound

import QtQuick
import qs.config
import qs.services
import qs.widgets

// Compact 16-bit Quick Settings control center from the taskbar:
// live status header, 2x3 hero control tiles (Wi-Fi, BT, DND, Awake, Auto-Night, Record),
// volume + mic + brightness card, and a clean 3-tab deck (System / Focus / GPU FX).
BarPopup {
    id: root

    property int activeTab: 0

    readonly property int gap: Theme.u * 2
    readonly property int cardPad: Theme.u * 4
    readonly property int btnH: Theme.u * 13
    readonly property int tileH: Theme.u * 26
    readonly property int smallIcon: Math.max(1, Theme.u - 1)
    readonly property color cardBg: Theme.dark ? Theme.mix(Theme.sunken, Theme.face, 0.28) : Theme.mix(Theme.face, Theme.bg, 0.16)
    readonly property color dividerColor: Qt.alpha(Theme.edge, Theme.dark ? 0.45 : 0.25)
    readonly property bool cozyCards: !Theme.hell && !Theme.relic && !Theme.mephisto && !Theme.zine && Theme.dark

    title: I18n.exe(I18n.t("быстро", "quick"))
    icon: "sparkle"
    contentWidth: Theme.u * 196
    contentHeight: col.implicitHeight
    onVisibleChanged: if (visible)
        ScreenTime.refresh()

    // Reusable 16-bit Control Tile with LED indicator, icon/sprite, title, and live sub-label
    component ControlTile: Item {
        id: tile

        property string titleText: ""
        property string subText: ""
        property string iconName: ""
        property bool active: false
        property bool danger: false
        signal clicked

        height: root.tileH

        Rectangle {
            color: {
                if (tile.danger && tile.active)
                    return Theme.danger;
                if (tile.active)
                    return tileMa.pressed ? Theme.mix(Theme.accent, Theme.sunken, 0.25) : Theme.accent;
                if (tileMa.pressed)
                    return Theme.sunken;
                return tileMa.containsMouse ? Theme.faceAlt : Theme.face;
            }
            anchors {
                fill: parent
                margins: root.cozyCards ? Theme.u : 0
            }
            border.width: root.cozyCards ? 0 : 1
            border.color: tile.active ? Theme.accent : Theme.edge
        }

        BorderImage {
            visible: root.cozyCards
            source: visible ? Qt.resolvedUrl("../../assets/classic/" + (tileMa.pressed ? "keycap_pressed.png" : (tileMa.containsMouse || tile.active) ? "keycap_hover.png" : "keycap_idle.png")) : ""
            smooth: false
            asynchronous: true
            anchors.fill: parent
            border {
                left: 6
                right: 6
                top: 6
                bottom: 6
            }
        }

        // Top row: icon on left + live status LED dot on right
        Item {
            height: Theme.u * 9
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: Theme.u * 3
                rightMargin: Theme.u * 3
                topMargin: Theme.u * 3
            }

            PxIcon {
                name: tile.iconName
                pixel: root.smallIcon
                ink: tile.active ? Theme.sunken : Theme.text
                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                }
            }

            // Crisp 16-bit LED status dot
            Rectangle {
                width: Theme.u * 3
                height: Theme.u * 3
                color: tile.danger && tile.active ? Theme.text : tile.active ? Theme.sunken : Theme.sunken
                border.width: 1
                border.color: tile.active ? Qt.alpha(Theme.sunken, 0.6) : Theme.edge
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }

                Rectangle {
                    visible: tile.active
                    color: tile.danger ? Theme.text : Theme.accent2
                    anchors {
                        fill: parent
                        margins: 1
                    }
                }
            }
        }

        // Bottom labels: title + live sub-status
        Column {
            spacing: 1
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                leftMargin: Theme.u * 3
                rightMargin: Theme.u * 3
                bottomMargin: Theme.u * 3
            }

            PxText {
                width: parent.width
                kind: "tiny"
                elide: Text.ElideRight
                color: tile.active ? Theme.sunken : Theme.text
                font.bold: true
                text: tile.titleText
            }

            PxText {
                width: parent.width
                kind: "tiny"
                elide: Text.ElideRight
                opacity: tile.active ? 0.85 : 0.72
                color: tile.active ? Theme.sunken : Theme.textDim
                text: tile.subText
            }
        }

        MouseArea {
            id: tileMa
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            anchors.fill: parent
            onClicked: tile.clicked()
        }
    }

    Column {
        id: col
        width: parent.width
        spacing: Theme.u * 3

        // ---- 1. Live Telemetry & Instant Utility Header ----
        Item {
            width: parent.width
            height: root.btnH

            Row {
                spacing: Theme.u * 3
                anchors {
                    left: parent.left
                    verticalCenter: parent.verticalCenter
                }

                // Battery pill (recessed 16-bit input_frame + Hi-Bit battery in Classic)
                PxBox {
                    visible: Power.hasBattery
                    width: batRow.implicitWidth + Theme.u * 6
                    height: root.btnH - Theme.u * 2
                    flat: true
                    outline: !root.cozyCards
                    edgeColor: Theme.edge
                    color: root.cozyCards ? Qt.rgba(0, 0, 0, 0) : root.cardBg
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        visible: root.cozyCards
                        color: Theme.sunken
                        anchors {
                            fill: parent
                            margins: 1
                        }
                    }
                    BorderImage {
                        visible: root.cozyCards
                        anchors.fill: parent
                        source: visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
                        horizontalTileMode: BorderImage.Stretch
                        verticalTileMode: BorderImage.Stretch
                        smooth: false
                        asynchronous: true
                        border {
                            left: 4
                            right: 4
                            top: 4
                            bottom: 4
                        }
                    }

                    Row {
                        id: batRow
                        spacing: Theme.u * 2
                        anchors.centerIn: parent

                        Image {
                            visible: root.cozyCards
                            width: 18
                            height: 18
                            anchors.verticalCenter: parent.verticalCenter
                            source: visible ? Qt.resolvedUrl("../../assets/classic/set_battery.png") : ""
                            sourceSize: Qt.size(48, 48)
                            smooth: false
                            mipmap: false
                            asynchronous: true
                        }
                        PxIcon {
                            visible: !root.cozyCards
                            name: Power.plugged ? "bolt" : "battery"
                            pixel: root.smallIcon
                            ink: Power.percent <= 20 && !Power.plugged ? Theme.danger : Theme.accent
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        PxText {
                            kind: "tiny"
                            font.bold: true
                            color: Power.percent <= 20 && !Power.plugged ? Theme.danger : Theme.text
                            text: Power.percent + "%"
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }

                // Today's screen time pill (recessed 16-bit input_frame in Classic)
                PxBox {
                    visible: ScreenTime.todaySummary !== ""
                    width: Math.min(Theme.u * 82, stRow.implicitWidth + Theme.u * 6)
                    height: root.btnH - Theme.u * 2
                    flat: true
                    outline: !root.cozyCards
                    edgeColor: Theme.edge
                    color: root.cozyCards ? Qt.rgba(0, 0, 0, 0) : root.cardBg
                    anchors.verticalCenter: parent.verticalCenter

                    Rectangle {
                        visible: root.cozyCards
                        color: Theme.sunken
                        anchors {
                            fill: parent
                            margins: 1
                        }
                    }
                    BorderImage {
                        visible: root.cozyCards
                        anchors.fill: parent
                        source: visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
                        horizontalTileMode: BorderImage.Stretch
                        verticalTileMode: BorderImage.Stretch
                        smooth: false
                        asynchronous: true
                        border {
                            left: 4
                            right: 4
                            top: 4
                            bottom: 4
                        }
                    }

                    Row {
                        id: stRow
                        spacing: Theme.u * 2
                        anchors.centerIn: parent

                        PxIcon {
                            name: "clock"
                            pixel: root.smallIcon
                            ink: Theme.textDim
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        PxText {
                            kind: "tiny"
                            color: Theme.textDim
                            elide: Text.ElideRight
                            text: ScreenTime.todaySummary.split("·")[0].trim()
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }
                }
            }

            // Right instant action buttons: Screenshot, Color Picker, Lock
            Row {
                spacing: root.gap
                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }

                PxButton {
                    width: root.btnH
                    height: root.btnH
                    compact: true
                    hpad: 0
                    icon: "camera"
                    iconPixel: root.smallIcon
                    onClicked: {
                        PopupManager.close(root);
                        Capture.screenshot();
                    }
                }

                PxButton {
                    width: root.btnH
                    height: root.btnH
                    compact: true
                    hpad: 0
                    icon: "sparkle"
                    iconPixel: root.smallIcon
                    checked: ColorPicker.busy
                    onClicked: {
                        PopupManager.close(root);
                        ColorPicker.pick();
                    }
                }

                PxButton {
                    width: root.btnH
                    height: root.btnH
                    compact: true
                    hpad: 0
                    iconPixel: root.smallIcon
                    icon: root.cozyCards ? "" : "lock"
                    onClicked: {
                        PopupManager.close(root);
                        Shell.lock();
                    }
                    Image {
                        visible: root.cozyCards
                        width: 16
                        height: 16
                        source: visible ? Qt.resolvedUrl("../../assets/classic/power_lock.png") : ""
                        sourceSize: Qt.size(32, 32)
                        smooth: false
                        mipmap: false
                        anchors.centerIn: parent
                    }
                }
            }
        }

        // ---- 2. Hero 2x3 Quick Control Tiles ----
        Grid {
            id: heroGrid
            width: parent.width
            columns: 3
            columnSpacing: root.gap
            rowSpacing: root.gap

            readonly property real tileW: Math.floor((width - columnSpacing * 2) / 3)

            ControlTile {
                width: heroGrid.tileW
                titleText: "Wi-Fi"
                subText: !Wifi.enabled ? I18n.t("Выкл", "Off") : Wifi.connected ? Wifi.connected.name : I18n.t("Поиск…", "Ready")
                iconName: Wifi.enabled ? "wifi" : "wifiOff"
                active: Wifi.enabled
                onClicked: Wifi.setEnabled(!Wifi.enabled)
            }

            ControlTile {
                width: heroGrid.tileW
                titleText: "Bluetooth"
                subText: !Bt.enabled ? I18n.t("Выкл", "Off") : Bt.connectedDevices.length > 0 ? I18n.t(Bt.connectedDevices.length + " подкл.", Bt.connectedDevices.length + " conn.") : I18n.t("Вкл", "On")
                iconName: Bt.enabled ? "bluetooth" : "bluetoothOff"
                active: Bt.enabled
                onClicked: Bt.setEnabled(!Bt.enabled)
            }

            ControlTile {
                width: heroGrid.width - heroGrid.tileW * 2 - heroGrid.columnSpacing * 2
                titleText: I18n.t("Тишина", "DND")
                subText: Config.notifications.dnd ? I18n.t("Вкл", "On") : I18n.t("Обычный", "Normal")
                iconName: "bell"
                active: Config.notifications.dnd
                onClicked: Config.notifications.dnd = !Config.notifications.dnd
            }

            ControlTile {
                width: heroGrid.tileW
                titleText: I18n.t("Не спать", "Awake")
                subText: Awake.active ? I18n.t("Активно", "Active") : I18n.t("Авто", "Auto")
                iconName: "sun"
                active: Awake.active
                onClicked: Awake.set("toggle")
            }

            ControlTile {
                width: heroGrid.tileW
                titleText: I18n.t("Авто-ночь", "Auto Night")
                subText: Config.umbriel.autoNight ? I18n.t("По часам", "Scheduled") : I18n.t("Выкл", "Off")
                iconName: "moon"
                active: Config.umbriel.autoNight
                onClicked: {
                    Config.umbriel.autoNight = !Config.umbriel.autoNight;
                    Niri.syncAutoNight();
                }
            }

            ControlTile {
                width: heroGrid.width - heroGrid.tileW * 2 - heroGrid.columnSpacing * 2
                titleText: I18n.t("Запись", "Record")
                subText: Capture.recording ? I18n.t("Идёт…", "REC") : I18n.t("Экран", "Screen")
                iconName: "monitor"
                active: Capture.recording
                danger: true
                onClicked: {
                    PopupManager.close(root);
                    Capture.record();
                }
            }
        }

        // ---- 3. Audio (Volume + Mic Mute) & Brightness Card ----
        PxBox {
            width: parent.width
            height: slidersCol.implicitHeight + root.cardPad * 2 + inset * 2
            flat: true
            outline: !root.cozyCards
            edgeColor: Theme.edge
            color: root.cardBg

            BorderImage {
                visible: root.cozyCards
                source: visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
                horizontalTileMode: BorderImage.Stretch
                verticalTileMode: BorderImage.Stretch
                smooth: false
                asynchronous: true
                anchors.fill: parent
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
                spacing: Theme.u * 3

                // Volume + inline Mic Mute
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
                            text: I18n.t("Звук и микрофон", "Audio & Mic")
                        }
                        PxText {
                            kind: "tiny"
                            color: Audio.muted ? Theme.textDim : Theme.accent
                            font.bold: true
                            text: Audio.muted ? I18n.t("Выкл", "Muted") : Math.round(Audio.volume * 100) + "%"
                            anchors.right: parent.right
                        }
                    }

                    Row {
                        width: parent.width
                        height: root.btnH
                        spacing: Theme.u * 2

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
                                width: 28
                                height: 28
                                source: visible ? Qt.resolvedUrl("../../assets/classic/" + (Audio.muted ? "osd_mute.png" : "osd_volume.png")) : ""
                                sourceSize: Qt.size(48, 48)
                                smooth: false
                                mipmap: false
                                anchors.centerIn: parent
                            }
                        }

                        PxSlider {
                            width: parent.width - root.btnH * 2 - parent.spacing * 2
                            from: 0
                            to: 1.5
                            value: Audio.volume
                            showValue: false
                            anchors.verticalCenter: parent.verticalCenter
                            onMoved: v => Audio.setVolume(v)
                        }

                        PxButton {
                            width: root.btnH
                            height: root.btnH
                            compact: true
                            hpad: 0
                            iconPixel: root.smallIcon
                            checked: Audio.micMuted
                            danger: Audio.micMuted
                            icon: root.cozyCards ? "" : (Audio.micMuted ? "micOff" : "mic")
                            onClicked: Audio.toggleMic()
                            Image {
                                visible: root.cozyCards
                                width: 28
                                height: 28
                                source: visible ? Qt.resolvedUrl("../../assets/classic/" + (Audio.micMuted ? "osd_mic_mute.png" : "osd_mic.png")) : ""
                                sourceSize: Qt.size(48, 48)
                                smooth: false
                                mipmap: false
                                anchors.centerIn: parent
                            }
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
                            kind: "tiny"
                            color: Theme.accent
                            font.bold: true
                            text: Math.round(Backlight.level * 100) + "%"
                            anchors.right: parent.right
                        }
                    }

                    Row {
                        width: parent.width
                        height: root.btnH
                        spacing: Theme.u * 2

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
                                width: 28
                                height: 28
                                source: visible ? Qt.resolvedUrl("../../assets/classic/osd_bright.png") : ""
                                sourceSize: Qt.size(48, 48)
                                smooth: false
                                mipmap: false
                                anchors.centerIn: parent
                            }
                        }

                        PxSlider {
                            width: parent.width - root.btnH - parent.spacing
                            from: 0.05
                            to: 1.0
                            value: Backlight.level
                            showValue: false
                            anchors.verticalCenter: parent.verticalCenter
                            onMoved: v => Backlight.set(v)
                        }
                    }
                }
            }
        }

        // ---- 4. Tabbed Control Deck (System / Focus / GPU FX) ----
        Row {
            id: tabRow
            width: parent.width
            spacing: root.gap
            readonly property real tabW: Math.floor((width - spacing * 2) / 3)

            PxButton {
                width: tabRow.tabW
                height: root.btnH
                compact: true
                checked: root.activeTab === 0
                text: I18n.t("Система", "System")
                onClicked: root.activeTab = 0
            }

            PxButton {
                width: tabRow.tabW
                height: root.btnH
                compact: true
                checked: root.activeTab === 1
                text: Timers.focusActive ? I18n.t("Фокус ●", "Focus ●") : I18n.t("Фокус", "Focus")
                onClicked: root.activeTab = 1
            }

            PxButton {
                width: tabRow.width - tabRow.tabW * 2 - tabRow.spacing * 2
                height: root.btnH
                compact: true
                checked: root.activeTab === 2
                text: I18n.t("Эффекты", "GPU FX")
                onClicked: root.activeTab = 2
            }
        }

        PxBox {
            width: parent.width
            height: deckContainer.implicitHeight + root.cardPad * 2 + inset * 2
            flat: true
            outline: !root.cozyCards
            edgeColor: Theme.edge
            color: root.cardBg

            BorderImage {
                visible: root.cozyCards
                source: visible ? Qt.resolvedUrl("../../assets/classic/input_frame.png") : ""
                horizontalTileMode: BorderImage.Stretch
                verticalTileMode: BorderImage.Stretch
                smooth: false
                asynchronous: true
                anchors.fill: parent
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

            Item {
                id: deckContainer
                x: root.cardPad
                y: root.cardPad
                width: parent.width - root.cardPad * 2
                implicitHeight: root.activeTab === 0 ? tabSys.implicitHeight : root.activeTab === 1 ? tabFocus.implicitHeight : tabFx.implicitHeight

                // -- TAB 0: System (Power + Modes + Layouts) --
                Column {
                    id: tabSys
                    visible: root.activeTab === 0
                    width: parent.width
                    spacing: Theme.u * 3

                    Column {
                        visible: Power.profilesAvailable
                        width: parent.width
                        spacing: Theme.u * 2

                        PxText {
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Профиль питания", "Power Profile")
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
                }

                // -- TAB 1: Focus (Pomodoro + Ambient + Screen Time) --
                Column {
                    id: tabFocus
                    visible: root.activeTab === 1
                    width: parent.width
                    spacing: Theme.u * 3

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
                                kind: "tiny"
                                color: Timers.focusActive ? Theme.accent : Theme.textDim
                                font.bold: Timers.focusActive
                                text: Timers.focusActive ? I18n.t("активен в Halo", "active in Halo") : I18n.t("Помодоро + Тишина", "Pomodoro + DND")
                                anchors.right: parent.right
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
                    }

                    Rectangle {
                        width: parent.width
                        height: 1
                        color: root.dividerColor
                    }

                    Column {
                        width: parent.width
                        spacing: Theme.u * 2

                        PxText {
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Фоновый звук", "Ambient Sound")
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

                    Item {
                        visible: ScreenTime.todaySummary !== ""
                        width: parent.width
                        height: stFullLbl.implicitHeight
                        PxText {
                            id: stFullLbl
                            kind: "tiny"
                            dim: true
                            text: I18n.t("Сегодня за ПК", "Today")
                        }
                        PxText {
                            kind: "tiny"
                            color: Theme.accent
                            font.bold: true
                            text: ScreenTime.todaySummary
                            anchors.right: parent.right
                        }
                    }
                }

                // -- TAB 2: GPU FX (Screen Filter + Border Glow + Blur + Reset) --
                Column {
                    id: tabFx
                    visible: root.activeTab === 2
                    width: parent.width
                    spacing: Theme.u * 3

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
                                text: I18n.t("Фильтр экрана", "Screen Filter")
                            }
                            PxText {
                                kind: "tiny"
                                dim: true
                                text: "GPU · 0% CPU"
                                anchors.right: parent.right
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

                    PxButton {
                        width: parent.width
                        height: root.btnH
                        compact: true
                        text: I18n.t("Сбросить все GPU-эффекты", "Reset all GPU FX")
                        onClicked: Niri.resetRuntimeConfig()
                    }
                }
            }
        }

        // ---- 5. Compact Footer ----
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
                text: I18n.t("Наборы", "Layouts")
                onClicked: {
                    PopupManager.close(root);
                    ProjectsHub.show();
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
                width: footerRow.width - footerRow.mainW - footerRow.sideW * 2 - footerRow.spacing * 3
                height: root.btnH
                compact: true
                hpad: Theme.u * 2
                checked: KeyCast.on
                text: "KeyCast"
                onClicked: KeyCast.toggle()
            }
        }
    }
}
