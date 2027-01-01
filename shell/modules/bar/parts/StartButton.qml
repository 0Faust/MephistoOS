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
    readonly property bool platedLook: Theme.plates !== "" && !hellish && !barInk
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

    implicitWidth: mosaicLook ? mosaicRow.implicitWidth : platedLook ? plated.implicitWidth : capsule ? cap.implicitWidth : btn.implicitWidth
    implicitHeight: mosaicLook ? mosaicRow.implicitHeight : platedLook ? plated.implicitHeight : btn.implicitHeight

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

    // the pixel looks: the theme's own plate, its emblem and the word
    Item {
        id: plated

        readonly property int k: Theme.plateScale
        readonly property bool down: platedMouse.pressed || root.open
        readonly property bool hovered: platedMouse.containsMouse

        visible: root.platedLook
        anchors.fill: parent
        implicitWidth: platedRow.implicitWidth + 16 * k
        implicitHeight: Theme.u * 17

        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Пуск", "Start")
        Accessible.focusable: true
        Accessible.onPressAction: Shell.toggleStart(root.screenName)

        SkinPlate {
            anchors.fill: parent
            plate: plated.down ? "startOn" : plated.hovered ? "startHover" : "start"
        }
        Row {
            id: platedRow
            spacing: 6 * plated.k
            anchors {
                centerIn: parent
                verticalCenterOffset: plated.down ? 0 : -plated.k
            }
            PxIcon {
                name: "start"
                pixel: Theme.u
                anchors.verticalCenter: parent.verticalCenter
            }
            PxText {
                visible: root.showWord
                text: root.labelText
                kind: Theme.relic || Theme.mephisto ? "title" : "body"
                font.pixelSize: Theme.relic || Theme.mephisto ? Theme.sizeBody * 2 : Theme.sizeBody
                color: plated.down ? "#fff6dc" : plated.hovered ? "#fff0c8" : "#f4e2c4"
                style: Text.Raised
                styleColor: "#c0100810"
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        MouseArea {
            id: platedMouse
            enabled: plated.visible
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
        visible: !root.mosaicLook && !root.capsule && !root.platedLook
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
        visible: !root.mosaicLook && root.capsule && !root.platedLook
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
