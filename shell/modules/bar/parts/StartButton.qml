import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// The bar's Start button: bespoke hi-bit/gothic/forged looks for Classic, Mephisto, and Relic,
// plus XP-style capsule and Hell/Zine fallbacks. Syncs geometry to Shell.startButtonRev so
// StartOverlay's mask and placement always match the button's true bounds.
Item {
    id: root

    property bool above: true
    property bool small: false
    property string screenName: ""
    property var barWindow: null
    property bool barInk: false
    property bool barGrid: false

    readonly property bool hellish: Angel.demon && !!Config.y2k.hellStart
    readonly property bool capsule: Config.bar.startButtonStyle === "capsule"
    readonly property bool open: Shell.startScreen !== "" && Shell.startScreen === screenName
    readonly property bool relicLook: Theme.relic && !hellish && !barInk
    readonly property bool mephistoLook: Theme.mephisto && !hellish && !barInk
    readonly property bool cozyStart: !hellish && !barInk && !Theme.relic && !Theme.mephisto && !Theme.zine && !Theme.mosaic
    readonly property bool showWord: !small && Config.bar.logoText !== false
    readonly property string labelText: Config.bar.startLabel && Config.bar.startLabel !== "MephistoOS" && Config.bar.startLabel !== "angelOS" ? Config.bar.startLabel : I18n.t("Пуск", "Start")
    readonly property string lowerLabel: Config.bar.startLabel && Config.bar.startLabel !== "MephistoOS" && Config.bar.startLabel !== "angelOS" ? Config.bar.startLabel : I18n.t("пуск", "start")

    // Mosaic: the button and the search box beside it, as on Windows 10's taskbar; both open
    // Start, which takes the keyboard to its own search
    readonly property bool mosaicLook: Theme.mosaic && !hellish && !barInk

    function handleClick(button) {
        if (button === Qt.LeftButton) {
            Shell.toggleStart(root.screenName);
        } else if (button === Qt.RightButton) {
            if (root.open)
                Shell.closeStart();
            else
                Shell.openSettings("bar");
        }
    }

    implicitWidth: mosaicLook ? mosaicRow.implicitWidth : mephistoLook ? mephistoBtn.implicitWidth : relicLook ? relicBtn.implicitWidth : cozyStart ? cozyBtn.implicitWidth : capsule ? cap.implicitWidth : btn.implicitWidth
    implicitHeight: mosaicLook ? mosaicRow.implicitHeight : mephistoLook ? mephistoBtn.implicitHeight : relicLook ? relicBtn.implicitHeight : cozyStart ? cozyBtn.implicitHeight : btn.implicitHeight

    onXChanged: if (screenName)
        Shell.notifyStartButton()
    onYChanged: if (screenName)
        Shell.notifyStartButton()
    onWidthChanged: if (screenName)
        Shell.notifyStartButton()
    onHeightChanged: if (screenName)
        Shell.notifyStartButton()

    Row {
        id: mosaicRow
        visible: root.mosaicLook
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.u * 2
        PxButton {
            width: Theme.fit(18)
            height: Theme.fit(18)
            flat: true
            checked: root.open
            icon: "grid"
            Accessible.name: I18n.t("Пуск", "Start")
            onClicked: root.handleClick(Qt.LeftButton)
            onRightClicked: root.handleClick(Qt.RightButton)
        }
        Rectangle {
            visible: root.showWord
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.fit(110)
            height: Theme.fit(16)
            radius: 6
            color: findArea.containsMouse || root.open ? Theme.mix(Theme.faceAlt, Theme.text, 0.1) : Theme.faceAlt
            Accessible.role: Accessible.Button
            Accessible.name: I18n.t("Поиск", "Search")
            Accessible.onPressAction: root.handleClick(Qt.LeftButton)
            Row {
                x: Theme.u * 5
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.u * 4
                PxIcon {
                    name: "search"
                    ink: Theme.textDim
                    exactPixel: 1.6
                    anchors.verticalCenter: parent.verticalCenter
                }
                PxText {
                    text: I18n.t("Найти программу или файл", "Find an app or a file")
                    color: Theme.textDim
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            MouseArea {
                id: findArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: e => root.handleClick(e.button)
            }
        }
    }

    // 1. Classic: Miniature 32-bit Hi-Bit Sony PVM studio CRT terminal unit
    //    Left bay: convex CRT glass with live glowing phosphor "M_" + blinking cursor + scanline sweep.
    //    Right bay: recessed brushed-graphite control deck with "Пуск", louvers, and physical power LED.
    Item {
        id: cozyBtn

        readonly property bool hovered: cozyMouse.containsMouse
        readonly property bool awake: hovered || root.open
        readonly property bool down: cozyMouse.pressed || root.open
        property bool cursorOn: true
        readonly property string pvmState: down ? "open" : hovered ? "hover" : "idle"
        readonly property string pvmSprite: (root.showWord ? "pvm_start_" : "pvm_start_compact_") + pvmState + ".png"

        visible: root.cozyStart
        anchors.fill: parent
        implicitWidth: root.showWord ? 112 : 36
        implicitHeight: 34

        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Пуск", "Start")
        Accessible.focusable: true
        Accessible.onPressAction: Shell.toggleStart(root.screenName)

        // Sculpted 32-bit Hi-Bit Sony PVM chassis (1:1 native pixel grid)
        Image {
            anchors.fill: parent
            source: cozyBtn.visible ? Qt.resolvedUrl("../../../assets/classic/" + cozyBtn.pvmSprite) : ""
            sourceSize: Qt.size(cozyBtn.implicitWidth, cozyBtn.implicitHeight)
            smooth: false
            mipmap: false
            asynchronous: true
        }

        // Left bay: Living CRT phosphor screen (proportionally aligned to PVM bezel)
        Item {
            id: crtScreen
            x: Math.round(parent.width * 5 / cozyBtn.implicitWidth)
            y: Math.round(parent.height * 5 / 34)
            width: Math.round(parent.width * 29 / cozyBtn.implicitWidth)
            height: Math.round(parent.height * 24 / 34)

            // Subtle adaptive Theme.accent phosphor backlight bloom on hover / open
            Rectangle {
                visible: cozyBtn.awake
                radius: 4
                color: Qt.alpha(Theme.accent, root.open ? 0.28 : 0.14)
                anchors {
                    fill: parent
                    margins: 2
                }
            }

            // Crisp CRT scanline sweep on hover
            Rectangle {
                id: crtSweep
                visible: !Motion.still && crtSweepAnim.running
                x: 2
                width: parent.width - 4
                height: 2
                color: Qt.alpha(Theme.hi, 0.35)
                NumberAnimation {
                    id: crtSweepAnim
                    target: crtSweep
                    property: "y"
                    from: 2
                    to: crtScreen.height - 4
                    duration: 260
                    easing.type: Easing.OutCubic
                }
            }

            // Glowing phosphor terminal prompt: "M_" (blinking cursor in idle, crisp active block when open)
            Row {
                spacing: 1
                anchors {
                    centerIn: parent
                    horizontalCenterOffset: cozyBtn.down ? 1 : 0
                    verticalCenterOffset: cozyBtn.down ? 1 : 0
                }

                PxText {
                    text: "M"
                    kind: "body"
                    font.bold: true
                    color: root.open ? "#fff4c8" : cozyBtn.hovered ? "#ffe296" : "#e5a54b"
                }
                Rectangle {
                    width: 4
                    height: root.open ? 7 : 2
                    color: root.open ? Theme.accent : cozyBtn.hovered ? "#ffe296" : "#d98b36"
                    opacity: root.open || cozyBtn.hovered || cozyBtn.cursorOn ? 1 : 0.18
                    anchors {
                        bottom: parent.bottom
                        bottomMargin: root.open ? 3 : 2
                    }
                }
            }
        }

        // Right bay: Recessed brushed-graphite control plate label (32-bit hardware silkscreen "ПУСК"/"START")
        Item {
            id: labelBay
            readonly property bool customLabel: !!(Config.bar.startLabel && Config.bar.startLabel !== "MephistoOS" && Config.bar.startLabel !== "angelOS")
            readonly property string labelLang: I18n.t("ru", "en")
            readonly property int spriteW: labelLang === "ru" ? 45 : 56
            readonly property int spriteH: 13
            visible: root.showWord
            x: 43
            y: Math.round(parent.height * 5 / 34)
            width: 56
            height: Math.round(parent.height * 24 / 34)

            Image {
                visible: !labelBay.customLabel
                width: labelBay.spriteW
                height: labelBay.spriteH
                source: visible && cozyBtn.visible ? Qt.resolvedUrl("../../../assets/classic/pvm_label_" + labelBay.labelLang + "_" + cozyBtn.pvmState + ".png") : ""
                sourceSize: Qt.size(labelBay.spriteW, labelBay.spriteH)
                smooth: false
                mipmap: false
                asynchronous: true
                anchors {
                    centerIn: parent
                    horizontalCenterOffset: cozyBtn.down ? 1 : 0
                    verticalCenterOffset: cozyBtn.down ? 1 : 0
                }
            }

            Item {
                visible: labelBay.customLabel
                width: cozyWord.implicitWidth + 1
                height: cozyWord.implicitHeight + 1
                anchors {
                    centerIn: parent
                    horizontalCenterOffset: cozyBtn.down ? 1 : 0
                    verticalCenterOffset: cozyBtn.down ? 1 : 0
                }

                Text {
                    x: 1
                    y: 1
                    text: root.labelText.toUpperCase()
                    color: Theme.edge
                    renderType: Text.NativeRendering
                    font {
                        family: "Departure Mono"
                        pixelSize: 11
                        bold: true
                        letterSpacing: 1
                    }
                }
                Text {
                    id: cozyWord
                    text: root.labelText.toUpperCase()
                    color: root.open ? "#ffe6a8" : cozyBtn.hovered ? Theme.hi : Theme.text
                    renderType: Text.NativeRendering
                    font {
                        family: "Departure Mono"
                        pixelSize: 11
                        bold: true
                        letterSpacing: 1
                    }
                }
            }

            // Subtle adaptive Theme.accent phosphor strip at bottom of faceplate when open
            Rectangle {
                visible: cozyBtn.awake
                width: root.open ? parent.width - 8 : Math.round((parent.width - 8) * 0.55)
                height: 1
                color: root.open ? Theme.accent : Qt.alpha(Theme.accent, 0.72)
                anchors {
                    horizontalCenter: parent.horizontalCenter
                    bottom: parent.bottom
                    bottomMargin: 1
                }
            }
        }

        // Physical recessed power LED (centered inside the circular PVM LED bezel)
        Item {
            visible: root.showWord
            x: Math.round(parent.width * 104 / 112) - 2
            y: Math.round(parent.height * 25 / 34) - 2
            width: 5
            height: 5

            Rectangle {
                visible: cozyBtn.awake
                anchors.centerIn: parent
                width: 7
                height: 7
                radius: 4
                color: root.open ? Qt.alpha("#5ef29c", 0.38) : Qt.alpha("#ffd470", 0.28)
            }
            Rectangle {
                anchors.centerIn: parent
                width: 3
                height: 3
                radius: 1
                color: root.open ? "#6ef7a8" : cozyBtn.hovered ? "#ffe184" : (cozyBtn.cursorOn ? "#d68632" : "#7d481a")
            }
        }

        // Gentle phosphor terminal cursor blink in idle
        Timer {
            interval: 850
            repeat: true
            running: cozyBtn.visible && !cozyBtn.awake && !Motion.still && !Shell.locked && !Idle.active
            onRunningChanged: if (!running)
                cozyBtn.cursorOn = true
            onTriggered: cozyBtn.cursorOn = !cozyBtn.cursorOn
        }

        MouseArea {
            id: cozyMouse
            enabled: cozyBtn.visible
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onEntered: if (!Motion.still)
                crtSweepAnim.restart()
            onClicked: e => root.handleClick(e.button)
        }
    }

    // 2. Mephisto: Unified forged-obsidian plate (9-slice BorderImage) + horned mask + ember bar
    Item {
        id: mephistoBtn

        readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
        readonly property bool down: mephistoMouse.pressed || root.open
        readonly property bool hovered: mephistoMouse.containsMouse
        readonly property int socketH: Theme.snapPx(30 * ps, Screen.devicePixelRatio)
        readonly property int maskSz: Theme.snapPx(22 * ps, Screen.devicePixelRatio)

        visible: root.mephistoLook
        anchors.fill: parent
        implicitWidth: Math.max(Theme.snapPx(36 * ps, Screen.devicePixelRatio), mephistoRow.implicitWidth + 16)
        implicitHeight: socketH

        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Пуск", "Start")
        Accessible.focusable: true
        Accessible.onPressAction: Shell.toggleStart(root.screenName)

        BorderImage {
            anchors {
                verticalCenter: parent.verticalCenter
                left: parent.left
            }
            width: parent.width
            height: mephistoBtn.socketH
            source: mephistoBtn.visible ? Qt.resolvedUrl("../../../assets/mephisto/mask_socket.png") : ""
            horizontalTileMode: BorderImage.Stretch
            verticalTileMode: BorderImage.Stretch
            smooth: false
            border {
                left: 8
                right: 8
                top: 8
                bottom: 8
            }
        }

        // Heated ember inner rim on hover / open
        Rectangle {
            visible: mephistoBtn.down || mephistoBtn.hovered
            anchors {
                verticalCenter: parent.verticalCenter
                left: parent.left
                leftMargin: 2
            }
            width: Math.max(0, parent.width - 4)
            height: Math.max(0, mephistoBtn.socketH - 4)
            color: mephistoBtn.down ? Qt.alpha(Theme.accent, 0.22) : Qt.alpha(Theme.accent, 0.10)
            border {
                width: 1
                color: mephistoBtn.down ? Theme.accent : Qt.alpha(Theme.accent, 0.72)
            }
        }

        // Glowing ember accent bar along bottom inner edge
        Rectangle {
            visible: mephistoBtn.down || mephistoBtn.hovered
            width: mephistoBtn.down ? Math.max(0, parent.width - 10) : Math.max(0, Math.round((parent.width - 10) * 0.65))
            height: 2
            color: Theme.accent
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: 2
            }
        }

        Row {
            id: mephistoRow
            spacing: 6
            anchors {
                centerIn: parent
                horizontalCenterOffset: mephistoBtn.down ? 1 : 0
                verticalCenterOffset: mephistoBtn.down ? 1 : 0
            }

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: mephistoBtn.maskSz
                height: mephistoBtn.maskSz
                source: mephistoBtn.visible ? Qt.resolvedUrl("../../../assets/mephisto/start_mask_24.png") : ""
                sourceSize: Qt.size(mephistoBtn.maskSz, mephistoBtn.maskSz)
                smooth: false
                mipmap: false
            }

            // Engraved vertical seam between mask and label
            Rectangle {
                visible: root.showWord
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: 15
                color: Theme.edge
                Rectangle {
                    anchors {
                        right: parent.right
                        top: parent.top
                        bottom: parent.bottom
                    }
                    width: 1
                    color: Theme.hi
                }
            }

            Item {
                visible: root.showWord
                anchors.verticalCenter: parent.verticalCenter
                width: mephistoWord.implicitWidth + 2
                height: mephistoWord.implicitHeight + 2

                PxText {
                    x: 1
                    y: 0
                    kind: "body"
                    font.bold: true
                    color: Theme.edge
                    text: root.labelText
                }
                PxText {
                    id: mephistoWord
                    y: -1
                    kind: "body"
                    font.bold: true
                    color: mephistoBtn.down || mephistoBtn.hovered ? Theme.mix(Theme.text, Theme.accent, 0.35) : Theme.text
                    text: root.labelText
                }
            }
        }

        MouseArea {
            id: mephistoMouse
            enabled: mephistoBtn.visible
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: e => root.handleClick(e.button)
        }
    }

    // 3. Relic: Gothic crimson-and-brass reliquary plate with gilded rivets and animated RelicCross
    Item {
        id: relicBtn

        readonly property int u: Theme.u
        readonly property bool down: relicMouse.pressed || root.open
        readonly property bool hovered: relicMouse.containsMouse

        visible: root.relicLook
        anchors.fill: parent
        implicitWidth: Math.max(u * 18, relicRow.implicitWidth + u * 8)
        implicitHeight: Math.max(u * 15, relicRow.implicitHeight + u * 4)

        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Пуск", "Start")
        Accessible.focusable: true
        Accessible.onPressAction: Shell.toggleStart(root.screenName)

        // Outer dark forged rim + crimson reliquary face
        Rectangle {
            anchors.fill: parent
            color: relicBtn.down ? Theme.mix(Theme.relicCrimson, Theme.edge, 0.35) : relicBtn.hovered ? Theme.mix(Theme.relicCrimson, Theme.relicGold, 0.14) : Theme.mix(Theme.face, Theme.relicCrimson, 0.72)
            border {
                width: relicBtn.u
                color: relicBtn.down || relicBtn.hovered ? Theme.relicGold : Theme.edge
            }
        }

        // Inner gilded bevel frame
        Rectangle {
            color: Qt.rgba(0, 0, 0, 0)
            anchors {
                fill: parent
                margins: relicBtn.u
            }
            border {
                width: relicBtn.u
                color: relicBtn.down ? Theme.mix(Theme.relicCrimson, Theme.edge, 0.6) : relicBtn.hovered ? Theme.mix(Theme.relicGold, Theme.hi, 0.35) : Qt.alpha(Theme.relicGold, 0.62)
            }
        }

        // 4 corner brass studs
        Rectangle {
            x: relicBtn.u * 2
            y: relicBtn.u * 2
            width: relicBtn.u
            height: relicBtn.u
            color: Theme.relicGold
        }
        Rectangle {
            y: relicBtn.u * 2
            width: relicBtn.u
            height: relicBtn.u
            color: Theme.relicGold
            anchors {
                right: parent.right
                rightMargin: relicBtn.u * 2
            }
        }
        Rectangle {
            x: relicBtn.u * 2
            width: relicBtn.u
            height: relicBtn.u
            color: Theme.relicGold
            anchors {
                bottom: parent.bottom
                bottomMargin: relicBtn.u * 2
            }
        }
        Rectangle {
            width: relicBtn.u
            height: relicBtn.u
            color: Theme.relicGold
            anchors {
                right: parent.right
                rightMargin: relicBtn.u * 2
                bottom: parent.bottom
                bottomMargin: relicBtn.u * 2
            }
        }

        Row {
            id: relicRow
            spacing: relicBtn.u * 2
            anchors {
                centerIn: parent
                horizontalCenterOffset: relicBtn.down ? relicBtn.u : 0
                verticalCenterOffset: relicBtn.down ? relicBtn.u : 0
            }

            RelicCross {
                anchors.verticalCenter: parent.verticalCenter
                pixel: Math.max(1, Math.floor(relicBtn.u * 0.55))
                animated: relicBtn.down || relicBtn.hovered
                gilt: relicBtn.down || relicBtn.hovered ? Theme.mix(Theme.relicGold, Theme.hi, 0.45) : Theme.relicGold
                shade: Theme.edge
            }

            Item {
                visible: root.showWord
                anchors.verticalCenter: parent.verticalCenter
                width: relicWord.implicitWidth + relicBtn.u
                height: relicWord.implicitHeight + relicBtn.u

                PxText {
                    x: relicBtn.u
                    y: 0
                    kind: "body"
                    font.bold: true
                    color: Theme.edge
                    text: root.labelText
                }
                PxText {
                    id: relicWord
                    y: -1
                    kind: "body"
                    font.bold: true
                    color: relicBtn.down || relicBtn.hovered ? Theme.mix(Theme.relicGold, Theme.hi, 0.55) : Theme.text
                    text: root.labelText
                }
            }
        }

        MouseArea {
            id: relicMouse
            enabled: relicBtn.visible
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: e => root.handleClick(e.button)
        }
    }

    // 4. Fallback classic bevelled button (Hell, Zine, barInk)
    PxButton {
        id: btn
        visible: !root.mosaicLook && !root.capsule && !root.mephistoLook && !root.relicLook && !root.cozyStart
        anchors.fill: parent
        Accessible.name: I18n.t("Пуск", "Start")
        text: ""
        icon: ""
        hell: root.hellish
        barInk: root.barInk
        flat: root.barGrid
        downColor: Theme.mix(Theme.face, Theme.lo, Theme.dark ? 0.6 : 0.45)
        implicitWidth: logo.implicitWidth + Theme.u * 8
        implicitHeight: Math.max(Theme.u * 15, logo.implicitHeight + Theme.u * 3)
        kind: root.small ? "body" : "title"
        checked: root.open
        compact: root.small

        AngelLogo {
            id: logo
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: btn.down ? Theme.u : 0
            anchors.verticalCenterOffset: btn.down ? Theme.u : 0
            emblemOnly: !root.showWord
            emblemName: emblemNames.includes(Config.bar.logoEmblem) ? Config.bar.logoEmblem : "sigil"
            horns: Angel.demon || Story.marked
            hell: root.hellish || root.barInk
        }

        onClicked: Shell.toggleStart(root.screenName)
        onRightClicked: root.handleClick(Qt.RightButton)
    }

    // 5. XP-style pixel capsule (fallback when hell/zine/barInk + capsule)
    Item {
        id: cap
        visible: !root.mosaicLook && root.capsule && !root.mephistoLook && !root.relicLook && !root.cozyStart
        anchors.fill: parent
        implicitWidth: u * 3 + content.implicitWidth + u * (3 + maxInset)

        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Пуск", "Start")
        Accessible.focusable: true
        Accessible.onPressAction: Shell.toggleStart(root.screenName)

        readonly property int u: Theme.u
        readonly property bool down: mouse.pressed || root.open
        readonly property bool hell: root.hellish || root.barInk
        readonly property bool relic: Theme.relic && !hell
        readonly property bool mephisto: Theme.mephisto && !hell
        readonly property bool cozy: !hell && !mephisto && !relic && !Theme.zine
        readonly property color base: hell ? (down ? Theme.mix(Theme.hellFace, Theme.hellBlood, 0.45) : mouse.containsMouse ? Theme.mix(Theme.hellBlood, Theme.hellEmber, 0.2) : Theme.hellBlood) : mephisto ? (down ? Theme.sunken : mouse.containsMouse ? Theme.hi : Theme.faceAlt) : relic ? (down ? Theme.mix(Theme.relicCrimson, Theme.edge, 0.4) : mouse.containsMouse ? Theme.mix(Theme.relicCrimson, Theme.relicGold, 0.22) : Theme.relicCrimson) : cozy ? (down ? Theme.mix(Theme.faceAlt, Theme.accent, 0.38) : mouse.containsMouse ? Theme.mix(Theme.faceAlt, Theme.accent, 0.24) : Theme.mix(Theme.face, Theme.accent, 0.14)) : down ? Theme.mix(Theme.accent, Theme.edge, 0.22) : mouse.containsMouse ? Theme.mix(Theme.accent, Theme.hi, 0.12) : Theme.accent
        readonly property color edge: hell ? Theme.hellEdge : mephisto ? (down || mouse.containsMouse ? Theme.accent : Theme.edge) : relic ? Theme.edge : cozy ? (down || mouse.containsMouse ? Theme.mix(Theme.edge, Theme.accent, 0.55) : Theme.edge) : Theme.edge
        readonly property color hi: relic ? (mouse.containsMouse || down ? Theme.mix(Theme.relicGold, Theme.hi, 0.4) : Theme.relicGold) : cozy ? Theme.mix(Theme.hi, Theme.accent, down || mouse.containsMouse ? 0.55 : 0.25) : Theme.mix(base, Theme.hi, 0.5)
        readonly property color lo: relic ? Theme.mix(Theme.relicCrimson, Theme.edge, 0.65) : cozy ? Theme.edge : Theme.mix(base, Theme.edge, 0.45)
        readonly property int cols: Math.max(1, Math.floor(width / u))
        readonly property int rows: Math.max(1, Math.floor(height / u))
        readonly property int maxInset: inset(0)
        function inset(r) {
            const R = rows / 2;
            const d = Math.abs(r - (rows - 1) / 2);
            return Math.round(0.8 * (R - Math.sqrt(Math.max(0, R * R - d * d))));
        }
        function outer(r) {
            return r < 0 || r >= rows ? 0 : cols - inset(r);
        }
        function inner(r) {
            return r < 1 || r > rows - 2 ? 0 : Math.min(outer(r - 1), outer(r), outer(r + 1)) - 1;
        }
        function face(r) {
            return Math.min(inner(r - 1), inner(r), inner(r + 1)) - 1;
        }
        function band(r) {
            const t = (r - 2) / Math.max(1, rows - 5);
            if (relic)
                return t < 0.18 ? Theme.mix(base, Theme.relicGold, 0.28) : t < 0.48 ? Theme.mix(base, Theme.hi, 0.12) : t < 0.82 ? base : Theme.mix(base, Theme.edge, 0.34);
            return t < 0.15 ? Theme.mix(base, Theme.hi, 0.32) : t < 0.45 ? Theme.mix(base, Theme.hi, 0.16) : t < 0.8 ? base : Theme.mix(base, Theme.edge, 0.18);
        }

        Repeater {
            model: cap.visible ? cap.rows : 0
            Item {
                id: line
                required property int index
                y: index * cap.u
                width: cap.width
                height: cap.u
                Rectangle {
                    width: cap.outer(line.index) * cap.u
                    height: cap.u
                    color: cap.edge
                }
                Rectangle {
                    visible: line.index > 0 && line.index < cap.rows - 1
                    x: cap.u
                    width: (cap.inner(line.index) - 1) * cap.u
                    height: cap.u
                    color: cap.down ? cap.hi : cap.lo
                }
                Rectangle {
                    visible: line.index > 0 && line.index < cap.rows - 2
                    x: cap.u
                    width: (cap.inner(line.index) - 2) * cap.u
                    height: cap.u
                    color: cap.down ? cap.lo : cap.hi
                }
                Rectangle {
                    visible: line.index > 1 && line.index < cap.rows - 2
                    x: cap.u * 2
                    width: Math.max(0, cap.face(line.index) - 2) * cap.u
                    height: cap.u
                    color: cap.band(line.index)
                }
            }
        }

        Row {
            id: content
            x: (root.small ? Math.max(1, Math.floor((cap.width - width) / cap.u / 2) - Math.floor(cap.maxInset / 2)) * cap.u : cap.u * 3) + (cap.down ? cap.u : 0)
            y: Math.floor((cap.height - height) / 2 / cap.u) * cap.u + (cap.down ? cap.u : 0)
            spacing: cap.u * 2

            AngelLogo {
                visible: !cap.relic && !cap.mephisto
                anchors.verticalCenter: parent.verticalCenter
                emblemOnly: true
                hell: cap.hell
            }
            Image {
                visible: cap.mephisto
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                source: cap.visible && cap.mephisto ? Qt.resolvedUrl("../../../assets/mephisto/start_mask_24.png") : ""
                sourceSize: Qt.size(22, 22)
                smooth: false
                mipmap: false
            }
            RelicCross {
                visible: cap.relic
                anchors.verticalCenter: parent.verticalCenter
                pixel: Math.max(1, Math.floor(cap.u * 0.5))
                animated: cap.down || mouse.containsMouse
                gilt: cap.down || mouse.containsMouse ? Theme.mix(Theme.relicGold, Theme.hi, 0.45) : Theme.relicGold
                shade: Theme.edge
            }
            Item {
                visible: root.showWord
                anchors.verticalCenter: parent.verticalCenter
                width: word.implicitWidth + cap.u
                height: word.implicitHeight + cap.u
                PxText {
                    x: cap.u
                    y: cap.u
                    text: word.text
                    kind: word.kind
                    color: cap.relic ? Theme.edge : cap.lo
                }
                PxText {
                    id: word
                    text: root.lowerLabel
                    kind: "title"
                    color: cap.hell ? Theme.hellText : cap.mephisto || cap.cozy ? Theme.text : cap.relic ? (mouse.containsMouse || cap.down ? Theme.mix(Theme.relicGold, Theme.hi, 0.45) : Theme.text) : Theme.selectText
                }
            }
        }

        Rectangle {
            id: capGlint
            visible: !cap.hell && !cap.mephisto && !Motion.still && glintAnim.running
            width: cap.u * 3
            height: Math.max(0, cap.height - cap.u * 4)
            y: cap.u * 2
            x: cap.u * 2
            color: Qt.alpha(Theme.hi, 0.28)
            NumberAnimation {
                id: glintAnim
                target: capGlint
                property: "x"
                from: cap.u * 2
                to: Math.max(cap.u * 2, cap.width - cap.u * 6)
                duration: 320
                easing.type: Easing.OutCubic
            }
        }

        MouseArea {
            id: mouse
            enabled: cap.visible
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onEntered: if (!Motion.still)
                glintAnim.restart()
            onClicked: e => root.handleClick(e.button)
        }
    }

    Component.onCompleted: if (screenName && barWindow)
        Shell.registerStartButton(screenName, root, barWindow)
    Component.onDestruction: Shell.unregisterStartButton(screenName, root)
}
