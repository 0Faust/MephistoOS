// The settings once in MainPage.qml (converted 23.10.2026 into the catalog, modules/settings/kit);
// from now on this file is where these settings live.
pragma ComponentBehavior: Bound
import QtQuick
import qs.config
import qs.services
import qs.widgets
import qs.modules.settings.kit

// Home («Комната настроек»): cozy 16-bit CRT desk banner with time-of-day greeting,
// 6 live quick-access cards with real mini-previews (palette, bar, volume, Wi-Fi,
// night light, screen), and a live system status card at the bottom.
CatPage {
    id: page

    readonly property bool cozyRoom: !Theme.relic && !Theme.mephisto && !Theme.hell && !Theme.zine && Theme.dark
    readonly property string greeting: {
        const h = new Date().getHours();
        if (h < 6)
            return I18n.t("Доброй ночи, ", "Good night, ");
        if (h < 12)
            return I18n.t("Доброе утро, ", "Good morning, ");
        if (h < 18)
            return I18n.t("Добрый день, ", "Good afternoon, ");
        return I18n.t("Добрый вечер, ", "Good evening, ");
    }
    readonly property string skinTitle: ({
            "classic": "Classic",
            "relic": "Relic",
            "mephisto": "Mephisto",
            "serp": "Serpantinum"
        })[Config.settingsUi.skin] || "Classic"
    readonly property string barEdgeLabel: ({
            "bottom": I18n.t("Снизу", "Bottom"),
            "top": I18n.t("Сверху", "Top"),
            "left": I18n.t("Слева", "Left"),
            "right": I18n.t("Справа", "Right")
        })[Config.bar.edge] || I18n.t("Снизу", "Bottom")
    readonly property var paletteSwatches: [
        Theme.sunken,
        Theme.faceAlt,
        Theme.accent,
        Theme.accent2,
        Theme.text
    ]

    property bool catHappy: false
    property int animTick: 0
    property int tilePick: 0
    property bool keysOn: false

    readonly property var quickCards: [
        {
            "num": "01",
            "id": "theme",
            "icon": "palette",
            "art": "room_theme.png",
            "title": I18n.t("Тема и стиль", "Theme & style"),
            "sub": page.skinTitle + " · " + (Theme.dark ? I18n.t("Тёмная", "Dark") : I18n.t("Светлая", "Light")),
            "kind": "palette"
        },
        {
            "num": "02",
            "id": "taskbar",
            "icon": "taskbar",
            "art": "room_taskbar.png",
            "title": I18n.t("Панель задач", "Taskbar & Start"),
            "sub": page.barEdgeLabel + " · " + Shell.screens.length + I18n.t(" экр.", " scr."),
            "kind": "bar"
        },
        {
            "num": "03",
            "id": "sound",
            "icon": Audio.muted ? "speakerMute" : "speaker",
            "art": "room_sound.png",
            "title": I18n.t("Звук и ритм", "Sound & rhythm"),
            "sub": !Audio.ready ? I18n.t("Нет вывода", "No output") : Audio.muted ? I18n.t("Без звука", "Muted") : Math.round(Audio.volume * 100) + "% · " + (Lyrics.playing ? I18n.t("играет", "playing") : I18n.t("тихо", "idle")),
            "kind": "sound"
        },
        {
            "num": "04",
            "id": "network",
            "icon": Wifi.enabled ? "wifi" : "wifiOff",
            "art": "room_network.png",
            "title": I18n.t("Сеть и связь", "Network & BT"),
            "sub": (Wifi.connected ? (Wifi.connected.name || "Wi-Fi") : Wifi.online ? I18n.t("Кабель", "Cable") : I18n.t("Офлайн", "Offline")) + (Bt.enabled ? " · BT" : ""),
            "kind": "network"
        },
        {
            "num": "05",
            "id": "night",
            "icon": "moon",
            "art": "room_night.png",
            "title": I18n.t("Ночной свет", "Night light"),
            "sub": ScreenTune.kelvin < 6400 ? I18n.t("Тёплый · ", "Warm · ") + ScreenTune.kelvin + " K" : I18n.t("Дневной · 6600 K", "Day · 6600 K"),
            "kind": "night"
        },
        {
            "num": "06",
            "id": "display",
            "icon": "monitor",
            "art": "room_display.png",
            "title": I18n.t("Экраны и обои", "Screens & walls"),
            "sub": Shell.primaryScreen ? (Shell.primaryScreen.width + "×" + Shell.primaryScreen.height) : I18n.t("Настройка экрана", "Display setup"),
            "kind": "display"
        }
    ]

    heading: I18n.t("Главная", "Home")
    subtitle: I18n.t("Начни печатать, чтобы найти настройку.", "Start typing to find a setting.")

    function go(id) {
        if (page.nav) {
            page.nav.settingsPage = id;
            page.nav.settingsSub = "";
        }
    }

    // ---- Hero: Cozy 16-bit Settings Room banner ----
    CatGroup {
        name: "profile"
        wide: true
        CatCustom {
            wide: true
            CatBox {
                Column {
                    width: parent.width
                    spacing: Theme.u * 4

                    // Greeting + version badge
                    Item {
                        width: parent.width
                        height: Math.max(greetCol.implicitHeight, badgeBox.height)
                        Column {
                            id: greetCol
                            spacing: Theme.u
                            anchors {
                                left: parent.left
                                right: badgeBox.left
                                rightMargin: Theme.u * 4
                                verticalCenter: parent.verticalCenter
                            }
                            PxText {
                                width: parent.width
                                text: page.greeting + StartPrefs.userName
                                kind: "title"
                                font.bold: true
                                elide: Text.ElideRight
                            }
                            PxText {
                                width: parent.width
                                text: I18n.t("Настрой всё под себя — начни печатать для поиска.", "Tune everything to your taste — start typing to search.")
                                kind: "tiny"
                                dim: true
                                elide: Text.ElideRight
                            }
                        }
                        PxBox {
                            id: badgeBox
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            flat: true
                            bevel: Math.max(1, Theme.u / 2)
                            width: badgeTxt.implicitWidth + Theme.u * 6
                            height: badgeTxt.implicitHeight + Theme.u * 3
                            color: Theme.mix(Theme.sunken, Theme.accent, 0.14)
                            edgeColor: Qt.alpha(Theme.accent, 0.55)
                            PxText {
                                id: badgeTxt
                                anchors.centerIn: parent
                                kind: "tiny"
                                color: Theme.accent2
                                text: page.skinTitle + " · " + (Updates.release ? Wallpapers.releaseLabel(Updates.release) : "MephistoOS")
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: page.go(SettingsTree.accountPage)
                            }
                        }
                    }

                    // Live 16-bit SDDM-style Cozy Night Desk banner (desk_scene.png + live CRT + steam + cat)
                    Item {
                        id: roomBanner
                        visible: page.cozyRoom
                        readonly property int s: Math.max(1, Math.min(2, Math.floor((width - 16) / 240)))
                        width: parent.width
                        height: 136 * s + 22 * s

                        // Cozy starry night room backdrop
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 2
                            gradient: Gradient {
                                GradientStop { position: 0.0; color: Theme.mix(Theme.sunken, "#0d0b14", 0.55) }
                                GradientStop { position: 0.65; color: Theme.mix(Theme.sunken, Theme.face, 0.25) }
                                GradientStop { position: 1.0; color: Theme.sunken }
                            }
                        }

                        // Subtle twinkling pixel stars in the backdrop
                        Repeater {
                            model: 16
                            Rectangle {
                                required property int index
                                readonly property real sx: ((index * 67 + 13) % 97) / 97.0
                                readonly property real sy: ((index * 37 + 7) % 61) / 97.0
                                x: Math.round(8 + sx * Math.max(0, roomBanner.width - 16))
                                y: Math.round(6 + sy * Math.max(0, roomBanner.height * 0.65))
                                width: index % 4 === 0 ? 2 : 1
                                height: width
                                color: index % 3 === 0 ? Theme.accent2 : Theme.accent
                                opacity: (page.animTick + index) % 4 === 0 ? 0.65 : 0.25
                            }
                        }

                        // Centered SDDM desk stage (exact 240*s x 136*s pixel coordinates from ClassicLook.qml)
                        Item {
                            id: deskStage
                            readonly property int s: roomBanner.s
                            width: 240 * s
                            height: 136 * s
                            anchors {
                                horizontalCenter: parent.horizontalCenter
                                bottom: parent.bottom
                                bottomMargin: 4
                            }

                            // Layered soft warm ambient halo from the retro desk lamp
                            Item {
                                x: 31 * deskStage.s
                                y: 66 * deskStage.s
                                Rectangle {
                                    width: 84 * deskStage.s
                                    height: 76 * deskStage.s
                                    radius: 42 * deskStage.s
                                    color: "#ffb84d"
                                    opacity: 0.06
                                    anchors.centerIn: parent
                                }
                                Rectangle {
                                    width: 58 * deskStage.s
                                    height: 52 * deskStage.s
                                    radius: 29 * deskStage.s
                                    color: "#ffc766"
                                    opacity: 0.08
                                    anchors.centerIn: parent
                                }
                                Rectangle {
                                    width: 34 * deskStage.s
                                    height: 30 * deskStage.s
                                    radius: 17 * deskStage.s
                                    color: "#ffe099"
                                    opacity: 0.11
                                    anchors.centerIn: parent
                                }
                            }

                            // Wallpaper-adaptive CRT phosphor aura
                            Rectangle {
                                x: 52 * deskStage.s
                                y: 8 * deskStage.s
                                width: 136 * deskStage.s
                                height: 92 * deskStage.s
                                radius: 16 * deskStage.s
                                color: Theme.accent
                                opacity: 0.15
                            }

                            // LIVE CRT MONITOR SCREEN (exact 104x60 cutout at x=68, y=22)
                            Item {
                                id: crtScreen
                                x: 68 * deskStage.s
                                y: 22 * deskStage.s
                                width: 104 * deskStage.s
                                height: 60 * deskStage.s

                                Rectangle {
                                    anchors.fill: parent
                                    color: Theme.sunken
                                }
                                Rectangle {
                                    anchors.fill: parent
                                    color: Theme.accent
                                    opacity: 0.08
                                }
                                Column {
                                    anchors.fill: parent
                                    spacing: deskStage.s
                                    opacity: 0.16
                                    Repeater {
                                        model: 30
                                        Rectangle {
                                            width: crtScreen.width
                                            height: Math.max(1, Math.floor(deskStage.s / 2))
                                            color: "#000000"
                                        }
                                    }
                                }

                                Column {
                                    spacing: 3 * deskStage.s
                                    anchors {
                                        fill: parent
                                        leftMargin: 6 * deskStage.s
                                        rightMargin: 6 * deskStage.s
                                        topMargin: 5 * deskStage.s
                                        bottomMargin: 4 * deskStage.s
                                    }

                                    Item {
                                        width: parent.width
                                        height: 8 * deskStage.s
                                        PxText {
                                            anchors.left: parent.left
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "> MEPHISTO-OS"
                                            kind: "tiny"
                                            font.bold: true
                                            color: Theme.accent
                                        }
                                        PxText {
                                            anchors.right: parent.right
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: "[" + page.skinTitle.toUpperCase() + "]"
                                            kind: "tiny"
                                            dim: true
                                        }
                                    }

                                    Rectangle {
                                        width: parent.width
                                        height: 1
                                        color: Theme.accent
                                        opacity: 0.35
                                    }

                                    PxText {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        text: page.greeting + StartPrefs.userName
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }

                                    PxText {
                                        width: parent.width
                                        horizontalAlignment: Text.AlignHCenter
                                        kind: "tiny"
                                        color: Theme.accent2
                                        elide: Text.ElideRight
                                        text: Updates.available
                                            ? I18n.t("ДОСТУПНО ОБНОВЛЕНИЕ ★", "UPDATE AVAILABLE ★")
                                            : I18n.t("СИСТЕМА ГОТОВА ★", "SYSTEM READY ★")
                                    }
                                }

                                // Curved CRT glass glare overlay
                                Image {
                                    anchors.fill: parent
                                    source: roomBanner.visible ? Qt.resolvedUrl("../../../assets/classic/crt_glare.png") : ""
                                    sourceSize: Qt.size(104, 60)
                                    smooth: false
                                    mipmap: false
                                    antialiasing: false
                                    asynchronous: true
                                }
                            }

                            // Pixelorama Cozy Night Desk foreground (exact SDDM artwork)
                            Image {
                                anchors.fill: parent
                                source: roomBanner.visible ? Qt.resolvedUrl("../../../assets/classic/desk_scene.png") : ""
                                sourceSize: Qt.size(240, 136)
                                smooth: false
                                mipmap: false
                                antialiasing: false
                                asynchronous: true
                            }

                            // Live glowing green monitor power LED
                            Rectangle {
                                x: 165 * deskStage.s
                                y: 90 * deskStage.s
                                width: 4 * deskStage.s
                                height: 3 * deskStage.s
                                color: "#5ce67e"
                                opacity: 0.92
                            }

                            // 4-frame animated coffee steam
                            Image {
                                x: 184 * deskStage.s
                                y: 62 * deskStage.s
                                width: 24 * deskStage.s
                                height: 28 * deskStage.s
                                source: roomBanner.visible ? Qt.resolvedUrl("../../../assets/classic/steam_" + (page.animTick % 4) + ".png") : ""
                                sourceSize: Qt.size(24, 28)
                                smooth: false
                                mipmap: false
                                antialiasing: false
                                asynchronous: true
                            }

                            // Interactive animated pixel cat perched on top of monitor (click to pet!)
                            Image {
                                x: 96 * deskStage.s
                                y: -10 * deskStage.s
                                width: 48 * deskStage.s
                                height: 32 * deskStage.s
                                source: roomBanner.visible ? Qt.resolvedUrl("../../../assets/classic/" + (page.catHappy ? "cat_happy.png" : (Math.floor(page.animTick / 2) % 2 === 0 ? "cat_sleep_0.png" : "cat_sleep_1.png"))) : ""
                                sourceSize: Qt.size(48, 32)
                                smooth: false
                                mipmap: false
                                antialiasing: false
                                asynchronous: true
                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        page.catHappy = true;
                                        catMoodReset.restart();
                                    }
                                }
                            }
                        }

                        // Crisp sunken pixel frame
                        BorderImage {
                            anchors.fill: parent
                            source: roomBanner.visible ? Qt.resolvedUrl("../../../assets/classic/input_frame.png") : ""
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

                        Timer {
                            interval: 340
                            repeat: true
                            running: page.showing && roomBanner.visible && !Motion.still
                            onTriggered: page.animTick = (page.animTick + 1) % 16
                        }
                        Timer {
                            id: catMoodReset
                            interval: 2200
                            onTriggered: page.catHappy = false
                        }
                    }
                }
            }
        }
    }

    // ---- Quick Access: 6 live visual cards (2x3) ----
    CatGroup {
        name: "tiles"
        wide: true
        CatCustom {
            wide: true
            keys: {
                "hint": I18n.t("←→ карточка, Enter — открыть «", "←→ card, Enter opens «") + (page.quickCards[page.tilePick] || page.quickCards[0]).title + "»",
                "step": d => page.tilePick = (page.tilePick + d + page.quickCards.length) % page.quickCards.length,
                "ok": () => page.go((page.quickCards[page.tilePick] || page.quickCards[0]).id),
                "focus": on => page.keysOn = on
            }
            CatBox {
                Column {
                    width: parent.width
                    spacing: Theme.u * 4

                    Row {
                        spacing: Theme.u * 3
                        PxIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "star"
                            pixel: Math.max(1, Theme.u - 1)
                            ink: Theme.accent2
                            fill: Theme.accent2
                            fill2: Theme.accent
                        }
                        PxText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: I18n.t("Быстрый доступ", "Quick access")
                            font.bold: true
                        }
                    }

                    Grid {
                        id: grid
                        width: parent.width
                        columns: Math.max(1, Math.min(2, Math.floor((width + spacing) / (Theme.fit(125) + spacing))))
                        spacing: Theme.u * 4
                        readonly property int cell: Math.floor((width - spacing * (columns - 1)) / columns)
                        Repeater {
                            model: page.quickCards.length
                            Item {
                                id: cardItem
                                required property int index
                                readonly property string cardId: page.quickCards[index].id
                                readonly property string cardNum: page.quickCards[index].num
                                readonly property string cardIcon: page.quickCards[index].icon
                                readonly property string cardArt: page.quickCards[index].art
                                readonly property string cardTitle: page.quickCards[index].title
                                readonly property string cardSub: page.quickCards[index].sub
                                readonly property string cardKind: page.quickCards[index].kind
                                readonly property bool picked: page.keysOn && page.tilePick === index
                                readonly property bool hovered: cardMouse.containsMouse || picked
                                width: grid.cell
                                height: Theme.u * 34

                                PxBox {
                                    anchors.fill: parent
                                    flat: true
                                    bevel: Math.max(1, Theme.u / 2)
                                    color: cardItem.hovered ? Theme.mix(Theme.toneFor("face", parent), Theme.accent, 0.14) : Theme.mix(Theme.toneFor("face", parent), Theme.toneFor("faceAlt", parent), 0.42)
                                    edgeColor: cardItem.hovered ? Theme.accent : Qt.alpha(Theme.toneFor("lo", parent), Theme.dark ? 0.9 : 0.5)
                                }

                                // Sunken icon badge on left
                                PxBox {
                                    id: iconWell
                                    width: Theme.u * 19
                                    height: Theme.u * 19
                                    flat: true
                                    bevel: Math.max(1, Theme.u / 2)
                                    color: Theme.sunken
                                    edgeColor: cardItem.hovered ? Qt.alpha(Theme.accent, 0.7) : Qt.alpha(Theme.lo, 0.8)
                                    anchors {
                                        left: parent.left
                                        leftMargin: Theme.u * 4
                                        verticalCenter: parent.verticalCenter
                                    }
                                    Image {
                                        visible: page.cozyRoom
                                        anchors.centerIn: parent
                                        width: 24
                                        height: 24
                                        source: page.cozyRoom ? Qt.resolvedUrl("../../../assets/classic/" + cardItem.cardArt) : ""
                                        sourceSize: Qt.size(24, 24)
                                        smooth: false
                                        mipmap: false
                                        antialiasing: false
                                        asynchronous: true
                                    }
                                    PxIcon {
                                        visible: !page.cozyRoom
                                        anchors.centerIn: parent
                                        name: cardItem.cardIcon
                                        pixel: Math.max(1, Math.round(Theme.u * 1.15))
                                        ink: cardItem.hovered ? Theme.accent : Theme.text
                                        fill: cardItem.hovered ? Theme.accent : Theme.accent2
                                        fill2: cardItem.hovered ? Theme.accent2 : Theme.textDim
                                        fill3: Theme.text
                                        light: Theme.text
                                        body: Theme.faceAlt
                                    }
                                }

                                // Card index number ("01".."06") top-right
                                PxText {
                                    text: cardItem.cardNum
                                    kind: "tiny"
                                    color: cardItem.hovered ? Theme.accent : Theme.textDim
                                    opacity: cardItem.hovered ? 0.95 : 0.65
                                    anchors {
                                        right: parent.right
                                        rightMargin: Theme.u * 4
                                        top: parent.top
                                        topMargin: Theme.u * 3
                                    }
                                }

                                // Title + live subtitle + live mini-preview
                                Column {
                                    spacing: Theme.u * 2
                                    anchors {
                                        left: iconWell.right
                                        leftMargin: Theme.u * 4
                                        right: parent.right
                                        rightMargin: Theme.u * 10
                                        verticalCenter: parent.verticalCenter
                                    }

                                    PxText {
                                        width: parent.width
                                        text: cardItem.cardTitle
                                        font.bold: true
                                        elide: Text.ElideRight
                                    }
                                    PxText {
                                        width: parent.width
                                        text: cardItem.cardSub
                                        kind: "tiny"
                                        dim: true
                                        elide: Text.ElideRight
                                    }

                                    // Live mini-visual per card kind
                                    Item {
                                        width: parent.width
                                        height: Theme.u * 5

                                        // 01: 5 live wallpaper-adaptive palette squares
                                        Row {
                                            visible: cardItem.cardKind === "palette"
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: Theme.u * 2
                                            Repeater {
                                                model: page.paletteSwatches
                                                Rectangle {
                                                    required property color modelData
                                                    width: Theme.u * 4
                                                    height: Theme.u * 4
                                                    color: modelData
                                                    border.width: 1
                                                    border.color: Qt.alpha(Theme.lo, 0.85)
                                                }
                                            }
                                        }

                                        // 02: mini taskbar schematic
                                        Rectangle {
                                            visible: cardItem.cardKind === "bar"
                                            anchors.verticalCenter: parent.verticalCenter
                                            width: Math.min(parent.width, Theme.u * 44)
                                            height: Theme.u * 4
                                            color: Theme.sunken
                                            border.width: 1
                                            border.color: Qt.alpha(Theme.lo, 0.85)
                                            Row {
                                                anchors.fill: parent
                                                anchors.margins: 2
                                                spacing: Theme.u
                                                Rectangle {
                                                    width: Theme.u * 6
                                                    height: parent.height
                                                    color: Theme.accent
                                                }
                                                Rectangle {
                                                    width: Theme.u * 10
                                                    height: parent.height
                                                    color: Qt.alpha(Theme.accent2, 0.55)
                                                }
                                                Rectangle {
                                                    width: Theme.u * 8
                                                    height: parent.height
                                                    color: Qt.alpha(Theme.textDim, 0.35)
                                                }
                                            }
                                        }

                                        // 03: live volume bar + mini eq
                                        Row {
                                            visible: cardItem.cardKind === "sound"
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: Theme.u * 3
                                            Rectangle {
                                                anchors.verticalCenter: parent.verticalCenter
                                                width: Math.min(cardItem.width * 0.34, Theme.u * 34)
                                                height: Theme.u * 2
                                                color: Theme.sunken
                                                Rectangle {
                                                    width: Math.round(parent.width * (Audio.muted ? 0 : Math.min(1, Audio.volume)))
                                                    height: parent.height
                                                    color: Audio.muted ? Theme.textDim : Theme.accent
                                                }
                                            }
                                            Row {
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 2
                                                Repeater {
                                                    model: [3, 6, 4, 8]
                                                    Rectangle {
                                                        required property int modelData
                                                        anchors.bottom: parent.bottom
                                                        width: Theme.u
                                                        height: Audio.muted ? 2 : modelData
                                                        color: Audio.muted ? Theme.textDim : Theme.accent2
                                                    }
                                                }
                                            }
                                        }

                                        // 04: live signal bars
                                        Row {
                                            visible: cardItem.cardKind === "network"
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: Theme.u
                                            Repeater {
                                                model: [3, 5, 7, 9, 10]
                                                Rectangle {
                                                    required property int modelData
                                                    required property int index
                                                    anchors.bottom: parent.bottom
                                                    width: Theme.u * 2
                                                    height: modelData
                                                    color: Wifi.online && index < 4 ? (index >= 2 ? Theme.accent : Theme.accent2) : Qt.alpha(Theme.textDim, 0.3)
                                                }
                                            }
                                        }

                                        // 05: night light temperature steps
                                        Row {
                                            visible: cardItem.cardKind === "night"
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: Theme.u
                                            Repeater {
                                                model: 5
                                                Rectangle {
                                                    required property int index
                                                    width: Theme.u * 4
                                                    height: Theme.u * 3
                                                    color: ScreenTune.kelvin < 6400 ? Qt.alpha(Theme.accent2, 0.45 + index * 0.12) : Qt.alpha(Theme.textDim, 0.25)
                                                    border.width: 1
                                                    border.color: Qt.alpha(Theme.lo, 0.7)
                                                }
                                            }
                                        }

                                        // 06: mini screen schematic
                                        Row {
                                            visible: cardItem.cardKind === "display"
                                            anchors.verticalCenter: parent.verticalCenter
                                            spacing: Theme.u * 2
                                            Repeater {
                                                model: Math.max(1, Math.min(3, Shell.screens.length))
                                                Rectangle {
                                                    width: Theme.u * 10
                                                    height: Theme.u * 5
                                                    color: Theme.sunken
                                                    border.width: 1
                                                    border.color: Theme.accent
                                                    Rectangle {
                                                        anchors.centerIn: parent
                                                        width: Theme.u * 2
                                                        height: Theme.u * 2
                                                        color: Theme.accent2
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                MouseArea {
                                    id: cardMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: page.go(cardItem.cardId)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- Bottom: Live System Status & Updates card ----
    CatGroup {
        name: "status"
        wide: true
        CatCustom {
            wide: true
            CatBox {
                Item {
                    width: parent.width
                    height: Math.max(statusCol.implicitHeight, checkBtn.height, Theme.u * 18)

                    PxBox {
                        id: statusIconBox
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.u * 19
                        height: Theme.u * 19
                        flat: true
                        bevel: Math.max(1, Theme.u / 2)
                        color: Updates.available ? Theme.mix(Theme.sunken, Theme.accent, 0.22) : Theme.sunken
                        edgeColor: Updates.available ? Theme.accent : Qt.alpha(Theme.lo, 0.8)
                        Image {
                            visible: page.cozyRoom
                            anchors.centerIn: parent
                            width: 24
                            height: 24
                            source: page.cozyRoom ? Qt.resolvedUrl("../../../assets/classic/room_updates.png") : ""
                            sourceSize: Qt.size(24, 24)
                            smooth: false
                            mipmap: false
                            antialiasing: false
                            asynchronous: true
                        }
                        PxIcon {
                            visible: !page.cozyRoom
                            anchors.centerIn: parent
                            name: Updates.available ? "download" : "check"
                            pixel: Theme.u
                            ink: Updates.available ? Theme.accent : Theme.accent2
                            fill: Updates.available ? Theme.accent : Theme.accent2
                            fill2: Theme.text
                            fill3: Theme.text
                            light: Theme.text
                            body: Theme.faceAlt
                        }
                    }

                    Column {
                        id: statusCol
                        spacing: Theme.u
                        anchors {
                            left: statusIconBox.right
                            leftMargin: Theme.u * 4
                            right: checkBtn.left
                            rightMargin: Theme.u * 4
                            verticalCenter: parent.verticalCenter
                        }
                        PxText {
                            width: parent.width
                            font.bold: true
                            elide: Text.ElideRight
                            text: Updates.available ? I18n.t("Доступно обновление", "Update available") : I18n.t("Система обновлена", "System is up to date")
                        }
                        PxText {
                            width: parent.width
                            kind: "tiny"
                            dim: true
                            elide: Text.ElideRight
                            text: (Updates.release ? Wallpapers.releaseLabel(Updates.release) : "MephistoOS") + (Config.wellbeing.track ? " · " + I18n.t("Сегодня ", "Today ") + Wellbeing.fmt(Wellbeing.todaySeconds) : "")
                        }
                    }

                    PxButton {
                        id: checkBtn
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        compact: true
                        accent: Updates.available
                        text: Updates.available ? I18n.t("Обновить", "Update") : I18n.t("Проверить", "Check")
                        onClicked: page.go("updates")
                    }
                }
            }
        }
    }
}
