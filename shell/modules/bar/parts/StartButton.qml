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
    readonly property bool cozyStart: !hellish && !barInk && !Theme.relic && !Theme.mephisto && !Theme.zine
    readonly property bool showWord: !small && Config.bar.logoText !== false
    readonly property string labelText: Config.bar.startLabel && Config.bar.startLabel !== "MephistoOS" && Config.bar.startLabel !== "angelOS" ? Config.bar.startLabel : I18n.t("Пуск", "Start")
    readonly property string lowerLabel: Config.bar.startLabel && Config.bar.startLabel !== "MephistoOS" && Config.bar.startLabel !== "angelOS" ? Config.bar.startLabel : I18n.t("пуск", "start")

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

    implicitWidth: mephistoLook ? mephistoBtn.implicitWidth : relicLook ? relicBtn.implicitWidth : cozyStart ? cozyBtn.implicitWidth : capsule ? cap.implicitWidth : btn.implicitWidth
    implicitHeight: mephistoLook ? mephistoBtn.implicitHeight : relicLook ? relicBtn.implicitHeight : cozyStart ? cozyBtn.implicitHeight : btn.implicitHeight

    onXChanged: if (screenName)
        Shell.notifyStartButton()
    onYChanged: if (screenName)
        Shell.notifyStartButton()
    onWidthChanged: if (screenName)
        Shell.notifyStartButton()
    onHeightChanged: if (screenName)
        Shell.notifyStartButton()

    // 1. Classic: Unified 32-bit Hi-Bit sculpted obsidian & antique-brass keycap with
    //    4-point arcane star-compass sigil, engraved divider, adaptive Theme.accent LED bar,
    //    2-frame idle star shimmer, and hover pixel glint sweep.
    Item {
        id: cozyBtn

        readonly property bool hovered: cozyMouse.containsMouse
        readonly property bool awake: hovered || root.open
        readonly property bool down: cozyMouse.pressed || root.open
        property bool shimmer: false
        readonly property string plateSprite: down ? "classic_start_plate_open.png" : hovered ? "classic_start_plate_hover.png" : "classic_start_plate_idle.png"
        readonly property string sigilSprite: root.open ? "classic_start_sigil_open.png" : hovered ? "classic_start_sigil_hover.png" : cozyBtn.shimmer ? "classic_start_sigil_idle1.png" : "classic_start_sigil_idle0.png"

        visible: root.cozyStart
        anchors.fill: parent
        implicitWidth: root.showWord ? Math.max(96, cozyRow.implicitWidth + 20) : 32
        implicitHeight: 32

        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Пуск", "Start")
        Accessible.focusable: true
        Accessible.onPressAction: Shell.toggleStart(root.screenName)

        // Unified 9-slice chamfered obsidian & brass-rivet keycap
        BorderImage {
            anchors.fill: parent
            source: cozyBtn.visible ? Qt.resolvedUrl("../../../assets/classic/" + cozyBtn.plateSprite) : ""
            horizontalTileMode: BorderImage.Stretch
            verticalTileMode: BorderImage.Stretch
            smooth: false
            asynchronous: true
            border {
                left: 8
                right: 8
                top: 8
                bottom: 8
            }
        }

        // Wallpaper-adaptive Theme.accent glow wash inside the keycap on hover / open
        Rectangle {
            visible: cozyBtn.awake
            color: Qt.alpha(Theme.accent, root.open ? 0.20 : 0.11)
            anchors {
                fill: parent
                margins: 2
            }
            border {
                width: 1
                color: Qt.alpha(Theme.accent, root.open ? 0.78 : 0.48)
            }
        }

        // Crisp 1-pixel-stepped hover glint sweep across the keycap
        Rectangle {
            id: cozyGlint
            visible: !Motion.still && cozyGlintAnim.running
            y: 3
            width: 6
            height: Math.max(0, parent.height - 6)
            color: Qt.alpha(Theme.hi, 0.22)
            NumberAnimation {
                id: cozyGlintAnim
                target: cozyGlint
                property: "x"
                from: 4
                to: Math.max(4, cozyBtn.width - 10)
                duration: 280
                easing.type: Easing.OutCubic
            }
        }

        // Recessed bottom status LED bar (adaptive Theme.accent)
        Rectangle {
            width: root.open ? Math.max(0, parent.width - 14) : cozyBtn.hovered ? Math.max(0, Math.round((parent.width - 14) * 0.65)) : Math.max(0, Math.round((parent.width - 14) * 0.32))
            height: 2
            color: root.open ? Theme.accent : cozyBtn.hovered ? Qt.alpha(Theme.accent, 0.82) : Qt.alpha(Theme.accent, 0.28)
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: 3
            }
            Behavior on width {
                NumberAnimation {
                    duration: Motion.still ? 1 : 140
                    easing.type: Easing.OutCubic
                }
            }
        }

        // Emblem socket + engraved brass divider + capitalized "Пуск" wordmark
        Row {
            id: cozyRow
            spacing: 6
            anchors {
                centerIn: parent
                horizontalCenterOffset: cozyBtn.down ? 1 : 0
                verticalCenterOffset: (cozyBtn.down ? 1 : 0) - 1
            }

            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: 20
                height: 20

                // Subtle warm halo behind the star-compass when active
                Rectangle {
                    visible: cozyBtn.awake
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    radius: 9
                    color: Qt.alpha(Theme.accent, root.open ? 0.32 : 0.16)
                }

                Image {
                    anchors.fill: parent
                    source: cozyBtn.visible ? Qt.resolvedUrl("../../../assets/classic/" + cozyBtn.sigilSprite) : ""
                    sourceSize: Qt.size(20, 20)
                    smooth: false
                    mipmap: false
                    asynchronous: true
                }
            }

            // Engraved vertical divider between star-compass and text
            Rectangle {
                visible: root.showWord
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: 14
                color: Theme.edge
                Rectangle {
                    width: 1
                    color: cozyBtn.awake ? Qt.alpha(Theme.accent, 0.65) : Qt.alpha(Theme.hi, 0.35)
                    anchors {
                        right: parent.right
                        top: parent.top
                        bottom: parent.bottom
                    }
                }
            }

            Item {
                visible: root.showWord
                anchors.verticalCenter: parent.verticalCenter
                width: cozyWord.implicitWidth + 1
                height: cozyWord.implicitHeight + 1

                PxText {
                    x: 1
                    y: 0
                    text: root.labelText
                    kind: "body"
                    font.bold: true
                    color: Theme.edge
                }
                PxText {
                    id: cozyWord
                    y: -1
                    text: root.labelText
                    kind: "body"
                    font.bold: true
                    color: root.open ? Theme.mix(Theme.text, Theme.accent, 0.38) : cozyBtn.hovered ? Theme.hi : Theme.text
                }
            }
        }

        // Gentle 2-frame idle shimmer for the arcane star-compass
        Timer {
            interval: 1400
            repeat: true
            running: cozyBtn.visible && !cozyBtn.awake && !Motion.still && !Shell.locked && !Idle.active
            onRunningChanged: if (!running)
                cozyBtn.shimmer = false
            onTriggered: cozyBtn.shimmer = !cozyBtn.shimmer
        }

        MouseArea {
            id: cozyMouse
            enabled: cozyBtn.visible
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onEntered: if (!Motion.still)
                cozyGlintAnim.restart()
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
        visible: !root.capsule && !root.mephistoLook && !root.relicLook && !root.cozyStart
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
        visible: root.capsule && !root.mephistoLook && !root.relicLook && !root.cozyStart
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
