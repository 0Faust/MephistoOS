import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// The bar's Start button, in the look Settings → Bar → Start → Button picks (bar.startButtonStyle):
// classic (the bevelled face with the logo) or capsule (an XP-like "start" pill in the accent).
Item {
    id: root

    property bool above: true
    property bool small: false
    property string screenName: ""
    property var barWindow: null
    // the hell bar (BarItem binds it): the classic face goes flat, the capsule takes hell's colours
    property bool barInk: false
    // the bar's grid (BarItem): the emblem stands bare like the icons beside it, the face only
    // under the pointer or while Start is open
    property bool barGrid: false

    // in hell (Y2K → Angel or demon → Start in hell) the button is hers: the circle's dark
    // colours and the Hell wordmark, still
    readonly property bool hellish: Angel.demon && !!Config.y2k.hellStart
    readonly property bool capsule: Config.bar.startButtonStyle === "capsule"
    readonly property bool open: Shell.startScreen !== "" && Shell.startScreen === screenName
    readonly property bool relicLook: Theme.relic && !hellish && !barInk
    readonly property bool mephistoLook: Theme.mephisto && !hellish && !barInk
    readonly property bool cozyStart: !hellish && !barInk && !relicLook && !mephistoLook && !Theme.zine

    implicitWidth: mephistoLook ? mephistoBtn.implicitWidth : cozyStart ? cozyBtn.implicitWidth : (capsule ? cap.implicitWidth : btn.implicitWidth)
    implicitHeight: mephistoLook ? mephistoBtn.implicitHeight : cozyStart ? cozyBtn.implicitHeight : btn.implicitHeight

    // Classic Hi-Bit circular antique-brass cat porthole medallion + tapered plum-enamel ribbon
    Item {
        id: cozyBtn
        readonly property bool showWord: !root.small && Config.bar.logoText !== false
        readonly property string word: Config.bar.startLabel && Config.bar.startLabel !== "MephistoOS" && Config.bar.startLabel !== "angelOS" ? Config.bar.startLabel : I18n.t("пуск", "start")
        readonly property bool awake: cozyMouse.containsMouse || root.open
        readonly property bool down: cozyMouse.pressed || root.open
        property bool breathe: false
        readonly property string medallionSprite: root.open ? "start_medallion_open.png" : cozyMouse.containsMouse ? "start_medallion_hover.png" : cozyBtn.breathe ? "start_medallion_idle_1.png" : "start_medallion_idle_0.png"
        readonly property string ribbonSprite: root.open ? "start_ribbon_open.png" : cozyMouse.containsMouse ? "start_ribbon_hover.png" : "start_ribbon_idle.png"
        readonly property int ribbonWidth: cozyBtn.showWord ? Math.max(78, cozyWord.implicitWidth + 42) : 0

        visible: root.cozyStart
        anchors.fill: parent
        implicitWidth: cozyBtn.showWord ? (26 + ribbonWidth) : 38
        implicitHeight: 30

        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Пуск", "Start")
        Accessible.focusable: true
        Accessible.onPressAction: Shell.toggleStart(root.screenName)

        // Tapered plum-velvet & brass-filigree ribbon tucking behind the 38x38 circular medallion
        Item {
            id: cozyRibbon
            visible: cozyBtn.showWord
            x: 26 + (cozyBtn.down ? 1 : 0)
            y: Math.round((parent.height - height) / 2) + (cozyBtn.down ? 1 : 0)
            width: cozyBtn.ribbonWidth
            height: 30
            z: 1

            BorderImage {
                anchors.fill: parent
                source: cozyRibbon.visible ? Qt.resolvedUrl("../../../assets/classic/" + cozyBtn.ribbonSprite) : ""
                horizontalTileMode: BorderImage.Stretch
                verticalTileMode: BorderImage.Stretch
                smooth: false
                asynchronous: true
                border {
                    left: 4
                    right: 14
                    top: 4
                    bottom: 4
                }
            }
            // Crisp pixel hover sheen sweep across ribbon
            Rectangle {
                id: cozyGlint
                visible: cozyRibbon.visible && !Motion.still && cozyGlintAnim.running
                width: 4
                height: parent.height - 6
                y: 3
                x: 10
                color: "#fff4d6"
                opacity: 0.24
                NumberAnimation {
                    id: cozyGlintAnim
                    target: cozyGlint
                    property: "x"
                    from: 10
                    to: Math.max(10, cozyRibbon.width - 18)
                    duration: 240
                    easing.type: Easing.OutCubic
                }
            }
            // Bold title label with crisp 1px dark drop shadow
            Item {
                x: 16
                anchors.verticalCenter: parent.verticalCenter
                width: cozyWord.implicitWidth + 1
                height: cozyWord.implicitHeight + 1

                PxText {
                    x: 1
                    y: 1
                    text: cozyBtn.word
                    kind: "title"
                    font.bold: true
                    color: "#0b0812"
                }
                PxText {
                    id: cozyWord
                    text: cozyBtn.word
                    kind: "title"
                    font.bold: true
                    color: root.open ? "#ffe49e" : cozyMouse.containsMouse ? "#fff4dc" : Theme.text
                }
            }
        }

        // Sculpted 38x38 circular antique-brass porthole medallion with reactive purple tabby cat
        Image {
            x: cozyBtn.down ? 1 : 0
            y: Math.round((parent.height - height) / 2) + (cozyBtn.down ? 1 : 0)
            width: 38
            height: 38
            z: 2
            source: cozyBtn.visible ? Qt.resolvedUrl("../../../assets/classic/" + cozyBtn.medallionSprite) : ""
            sourceSize: Qt.size(38, 38)
            smooth: false
            mipmap: false
            asynchronous: true
        }

        // Gentle idle breathing bob for the resting studio cat
        Timer {
            interval: 1300
            repeat: true
            running: cozyBtn.visible && !cozyBtn.awake && !Motion.still && !Shell.locked && !Idle.active
            onRunningChanged: if (!running)
                cozyBtn.breathe = false
            onTriggered: cozyBtn.breathe = !cozyBtn.breathe
        }

        MouseArea {
            id: cozyMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onEntered: if (!Motion.still && !root.open)
                cozyGlintAnim.restart()
            onClicked: Shell.toggleStart(root.screenName)
        }
    }

    // Dedicated Mephisto v5 Start button: single unified forged-iron socket (9-slice BorderImage)
    // with 36x36 horned mask at native 1:1 pixel grid and recessed forged label.
    Item {
        id: mephistoBtn
        visible: root.mephistoLook
        anchors.fill: parent

        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Пуск", "Start")
        Accessible.focusable: true
        Accessible.onPressAction: Shell.toggleStart(root.screenName)

        readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
        readonly property bool down: mephistoMouse.pressed || root.open
        readonly property bool hovered: mephistoMouse.containsMouse
        readonly property bool showWord: !root.small && Config.bar.logoText !== false
        readonly property int socketH: Theme.snapPx(30 * ps, Screen.devicePixelRatio)
        readonly property int maskSz: Theme.snapPx(24 * ps, Screen.devicePixelRatio)
        readonly property int baseW: Theme.snapPx(36 * ps, Screen.devicePixelRatio)

        implicitWidth: showWord ? (baseW + mephistoWord.implicitWidth + 16) : baseW
        implicitHeight: socketH

        // Unified forged-iron plate with corner rivets and bevelled socket
        BorderImage {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            width: parent.width
            height: mephistoBtn.socketH
            source: root.mephistoLook ? Qt.resolvedUrl("../../../assets/mephisto/mask_socket.png") : ""
            border.left: 8
            border.right: 8
            border.top: 8
            border.bottom: 8
            horizontalTileMode: BorderImage.Stretch
            verticalTileMode: BorderImage.Stretch
            smooth: false
        }

        // Subtle heated inner rim on hover / open
        Rectangle {
            visible: mephistoBtn.down || mephistoBtn.hovered
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 2
            width: Math.max(0, parent.width - 4)
            height: Math.max(0, mephistoBtn.socketH - 4)
            color: mephistoBtn.down ? Qt.alpha(Theme.accent, 0.16) : Qt.alpha(Theme.accent, 0.08)
            border.width: 1
            border.color: mephistoBtn.down ? Theme.accent : Qt.alpha(Theme.accent, 0.72)
        }

        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.leftMargin: 6
            spacing: 5

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: mephistoBtn.maskSz
                height: mephistoBtn.maskSz
                source: root.mephistoLook ? Qt.resolvedUrl("../../../assets/mephisto/start_mask_24.png") : ""
                smooth: false
                mipmap: false
            }

            // Engraved vertical seam between mask and label
            Rectangle {
                visible: mephistoBtn.showWord
                anchors.verticalCenter: parent.verticalCenter
                width: 2
                height: 16
                color: "#090607"
                Rectangle {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: 1
                    color: "#3d2a28"
                }
            }

            Item {
                visible: mephistoBtn.showWord
                anchors.verticalCenter: parent.verticalCenter
                width: mephistoWord.implicitWidth + 2
                height: mephistoWord.implicitHeight + 2

                PxText {
                    x: 1 + (mephistoBtn.down ? 1 : 0)
                    y: 1 + (mephistoBtn.down ? 1 : 0)
                    kind: "title"
                    color: "#080405"
                    text: mephistoWord.text
                }
                PxText {
                    id: mephistoWord
                    x: mephistoBtn.down ? 1 : 0
                    y: mephistoBtn.down ? 1 : 0
                    kind: "title"
                    color: mephistoBtn.down || mephistoBtn.hovered ? "#ffcf9e" : "#e8dfd6"
                    text: I18n.t("Пуск", "Start")
                }
            }
        }

        MouseArea {
            id: mephistoMouse
            enabled: root.mephistoLook
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: e => {
                if (e.button === Qt.LeftButton)
                    Shell.toggleStart(root.screenName);
            }
        }
    }

    PxButton {
        id: btn
        visible: !root.capsule && !root.mephistoLook && !root.cozyStart
        anchors.fill: parent
        // screen readers (widgets/A11y.js): what this icon is
        Accessible.name: I18n.t("Пуск", "Start")
        text: ""
        icon: ""
        hell: root.hellish
        barInk: root.barInk
        flat: root.barGrid && !root.relicLook
        // pushed in (or Start open): a darker face, not the accent tint the logo's own colours vanish into
        downColor: root.relicLook ? Theme.mix(Theme.face, Theme.relicCrimson, 0.55) : Theme.mix(Theme.face, Theme.lo, Theme.dark ? 0.6 : 0.45)
        accent: root.relicLook && root.open
        implicitWidth: (root.mephistoLook ? (root.small ? 44 : 44 + wordClassic.implicitWidth + 14) : logo.implicitWidth) + (root.mephistoLook ? 0 : Theme.u * 8)
        implicitHeight: root.mephistoLook ? Math.max(Theme.u * 15, 36) : Math.max(Theme.u * 15, logo.implicitHeight + Theme.u * 3)
        AngelLogo {
            id: logo
            visible: !root.mephistoLook
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: btn.down ? Theme.u : 0
            anchors.verticalCenterOffset: btn.down ? Theme.u : 0
            // Settings → Bar → Logo → "Wordmark on the Start button": off leaves the emblem
            emblemOnly: root.small || Config.bar.logoText === false
            emblemName: emblemNames.includes(Config.bar.logoEmblem) ? Config.bar.logoEmblem : "sigil"
            horns: Angel.demon || Story.marked
            hell: root.hellish || root.barInk
        }
        Row {
            visible: root.mephistoLook
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: btn.down ? Theme.u : 0
            anchors.verticalCenterOffset: btn.down ? Theme.u : 0
            spacing: 4
            Item {
                anchors.verticalCenter: parent.verticalCenter
                readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
                width: Theme.snapPx(44 * ps, Screen.devicePixelRatio)
                height: Theme.snapPx(36 * ps, Screen.devicePixelRatio)
                Image {
                    anchors.fill: parent
                    source: root.mephistoLook ? Qt.resolvedUrl("../../../assets/mephisto/mask_socket.png") : ""
                    smooth: false
                    mipmap: false
                }
                Image {
                    anchors.centerIn: parent
                    width: Theme.snapPx(36 * parent.ps, Screen.devicePixelRatio)
                    height: Theme.snapPx(36 * parent.ps, Screen.devicePixelRatio)
                    source: root.mephistoLook ? Qt.resolvedUrl("../../../assets/mephisto/start_mask.png") : ""
                    smooth: false
                    mipmap: false
                    fillMode: Image.PreserveAspectFit
                }
            }
            PxText {
                id: wordClassic
                visible: !root.small && Config.bar.logoText !== false
                anchors.verticalCenter: parent.verticalCenter
                kind: "title"
                color: Theme.text
                text: I18n.t("пуск", "start")
            }
        }
        kind: root.small ? "body" : "title"
        checked: root.open
        compact: root.small
        onClicked: Shell.toggleStart(root.screenName)
    }

    // The capsule: a square left end, a stepped round right end, a one-pixel outline, a light
    // bevel top-left and a dark one bottom-right, the face in whole-pixel bands (no smooth
    // gradients). Drawn row by row so every edge lands on the art-pixel grid.
    Item {
        id: cap
        visible: root.capsule && !root.mephistoLook && !root.cozyStart
        anchors.fill: parent

        Accessible.role: Accessible.Button
        Accessible.name: I18n.t("Пуск", "Start")
        Accessible.focusable: true
        Accessible.onPressAction: Shell.toggleStart(root.screenName)

        readonly property int u: Theme.u
        readonly property bool down: mouse.pressed || root.open
        readonly property bool hell: root.hellish || root.barInk
        readonly property bool relic: root.relicLook
        readonly property bool mephisto: root.mephistoLook
        readonly property bool cozy: !hell && !mephisto && !relic && !Theme.zine
        // a label of the user's own (bar.startLabel, e.g. hell's "hellOS") replaces "start"
        readonly property string label: Config.bar.startLabel && Config.bar.startLabel !== "MephistoOS" && Config.bar.startLabel !== "angelOS" ? Config.bar.startLabel : I18n.t("пуск", "start")
        readonly property color base: hell ? (down ? Theme.mix(Theme.hellFace, Theme.hellBlood, 0.45) : mouse.containsMouse ? Theme.mix(Theme.hellBlood, Theme.hellEmber, 0.2) : Theme.hellBlood) : mephisto ? (down ? Theme.sunken : mouse.containsMouse ? Theme.hi : Theme.faceAlt) : relic ? (down ? "#6b101d" : mouse.containsMouse ? "#bd2435" : Theme.relicCrimson) : cozy ? (down ? Theme.mix(Theme.faceAlt, Theme.accent, 0.38) : mouse.containsMouse ? Theme.mix(Theme.faceAlt, Theme.accent, 0.24) : Theme.mix(Theme.face, Theme.accent, 0.14)) : down ? Theme.mix(Theme.accent, "#000000", 0.22) : mouse.containsMouse ? Theme.mix(Theme.accent, "#ffffff", 0.12) : Theme.accent
        readonly property color edge: hell ? Theme.hellEdge : mephisto ? (down || mouse.containsMouse ? Theme.accent : Theme.edge) : relic ? "#090406" : cozy ? (down || mouse.containsMouse ? Theme.mix(Theme.edge, Theme.accent, 0.55) : Theme.edge) : Theme.edge
        readonly property color hi: relic ? (mouse.containsMouse || down ? "#ffe39e" : Theme.relicGold) : cozy ? Theme.mix(Theme.hi, Theme.accent, down || mouse.containsMouse ? 0.55 : 0.25) : Theme.mix(base, "#ffffff", 0.5)
        readonly property color lo: relic ? "#2b060d" : cozy ? Theme.edge : Theme.mix(base, "#000000", 0.45)
        readonly property int cols: Math.floor(width / u)
        readonly property int rows: Math.floor(height / u)
        // the right end's step per row: a circle squashed to 0.8 of the half-height
        readonly property int maxInset: inset(0)
        function inset(r) {
            const R = rows / 2, d = Math.abs(r - (rows - 1) / 2);
            return Math.round(0.8 * (R - Math.sqrt(Math.max(0, R * R - d * d))));
        }
        // right ends, in art pixels: the outline, the bevel inside it, the face inside that
        function outer(r) {
            return r < 0 || r >= rows ? 0 : cols - inset(r);
        }
        function inner(r) {
            return r < 1 || r > rows - 2 ? 0 : Math.min(outer(r - 1), outer(r), outer(r + 1)) - 1;
        }
        function face(r) {
            return Math.min(inner(r - 1), inner(r), inner(r + 1)) - 1;
        }
        // stepped gloss: a lit top band, a softer one, the accent, a darker foot
        function band(r) {
            const t = (r - 2) / Math.max(1, rows - 5);
            if (relic)
                return t < 0.18 ? Theme.mix(base, "#f0c46c", 0.28) : t < 0.48 ? Theme.mix(base, "#ffffff", 0.12) : t < 0.82 ? base : Theme.mix(base, "#090406", 0.34);
            return t < 0.15 ? Theme.mix(base, "#ffffff", 0.32) : t < 0.45 ? Theme.mix(base, "#ffffff", 0.16) : t < 0.8 ? base : Theme.mix(base, "#000000", 0.18);
        }

        implicitWidth: u * 3 + content.implicitWidth + u * (3 + inset(0))

        Repeater {
            model: cap.rows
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
                // the bevel: lo everywhere, hi over it short of the right end and the bottom row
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
            // emblem only (a side or compact bar): centred in the straight part
            x: (root.small ? Math.max(1, Math.floor((cap.width - width) / cap.u / 2) - Math.floor(cap.maxInset / 2)) * cap.u : cap.u * 3) + (cap.down ? cap.u : 0)
            y: Math.floor((cap.height - height) / 2 / cap.u) * cap.u + (cap.down ? cap.u : 0)
            spacing: cap.u * 2
            AngelLogo {
                visible: !cap.relic && !cap.mephisto
                anchors.verticalCenter: parent.verticalCenter
                emblemOnly: true
                hell: cap.hell
            }
            Item {
                visible: cap.mephisto
                anchors.verticalCenter: parent.verticalCenter
                readonly property real ps: Theme.artScaleV5(Screen.devicePixelRatio)
                width: Theme.snapPx(34 * ps, Screen.devicePixelRatio)
                height: Theme.snapPx(30 * ps, Screen.devicePixelRatio)
                Image {
                    anchors.fill: parent
                    source: cap.mephisto ? Qt.resolvedUrl("../../../assets/mephisto/mask_socket.png") : ""
                    smooth: false
                    mipmap: false
                    fillMode: Image.PreserveAspectFit
                }
                Image {
                    anchors.centerIn: parent
                    width: Theme.snapPx(28 * parent.ps, Screen.devicePixelRatio)
                    height: Theme.snapPx(28 * parent.ps, Screen.devicePixelRatio)
                    source: cap.mephisto ? Qt.resolvedUrl("../../../assets/mephisto/start_mask.png") : ""
                    smooth: false
                    mipmap: false
                    fillMode: Image.PreserveAspectFit
                }
            }
            RelicCross {
                visible: cap.relic
                anchors.verticalCenter: parent.verticalCenter
                pixel: Math.max(1, Math.floor(cap.u * 0.5))
                animated: cap.down || mouse.containsMouse
                gilt: cap.down || mouse.containsMouse ? "#ffe39e" : Theme.relicGold
                shade: "#3a0710"
            }
            Item {
                visible: !root.small
                anchors.verticalCenter: parent.verticalCenter
                width: word.implicitWidth + cap.u
                height: word.implicitHeight + cap.u
                // a hard one-pixel drop so the word reads on every band
                PxText {
                    x: cap.u
                    y: cap.u
                    text: word.text
                    kind: word.kind
                    color: cap.relic ? "#140407" : cap.lo
                }
                PxText {
                    id: word
                    text: cap.label
                    kind: "title"
                    color: cap.hell ? Theme.hellText : cap.mephisto || cap.cozy ? Theme.text : cap.relic ? (mouse.containsMouse || cap.down ? "#ffe39e" : "#faecc8") : Theme.selectText
                }
            }
        }

        // Crisp pixel hover glint sweep across the Classic Start capsule (no clip needed)
        Rectangle {
            id: capGlint
            visible: !cap.hell && !cap.mephisto && !Motion.still && glintAnim.running
            width: cap.u * 3
            height: Math.max(0, cap.height - cap.u * 4)
            y: cap.u * 2
            x: cap.u * 2
            color: "#ffffff"
            opacity: 0.24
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
            enabled: root.capsule
            anchors.fill: parent
            hoverEnabled: true
            // right clicks are taken (and dropped) as on the classic button
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onEntered: if (!Motion.still)
                glintAnim.restart()
            onClicked: e => {
                if (e.button === Qt.LeftButton)
                    Shell.toggleStart(root.screenName);
            }
        }
    }

    // the Start overlay opens right above/below this button
    Component.onCompleted: if (screenName && barWindow)
        Shell.registerStartButton(screenName, root, barWindow)
    Component.onDestruction: Shell.unregisterStartButton(screenName, root)
}
