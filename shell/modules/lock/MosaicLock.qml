pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Window
import Quickshell
import Quickshell.Widgets
import qs.config
import qs.services
import qs.widgets

// The Mosaic lock (Settings → Lock → Look): the wallpaper under an even veil, a light clock in
// the lower left corner, and in the middle a card of frosted glass: a round portrait, the name and
// one rounded field with the button in it. Lower right: what is next (MosaicLockNext). Line icons, a smooth font, the accent of the theme in use. The login screen
// has the same look (extras/sddm/mephistoos/MosaicLook.qml).
Item {
    id: root

    required property string screenName
    required property bool primary
    required property var lockScope
    required property date now
    property bool preview: false

    readonly property var ws: Niri.activeWorkspace(screenName)
    readonly property string wall: Wallpapers.lockWall(screenName, ws ? ws.idx : 1)
    readonly property bool reactions: Config.lock.reactions && !Motion.still
    // one step of the layout: 1 on 1080p, by the short side, times Settings → Lock → Size
    readonly property real s: Math.max(0.66, Math.min(width, height) / 1080)
    readonly property real k: s * (0.7 + 0.2 * (Config.lock.size || 1.5))
    readonly property int margin: Math.round(56 * s)
    readonly property string family: "Noto Sans"
    // the card is dark day and night: a day accent (a deep one) is lifted to read on it
    readonly property color accent: Theme.luminance(Theme.accent) < 0.35 ? Theme.mix(Theme.accent, "#ffffff", 0.5) : Theme.accent
    readonly property color accentInk: "#16171b"
    readonly property color bad: "#ff8a80"
    readonly property color card: Qt.rgba(0.07, 0.075, 0.09, 0.66)
    readonly property string userName: StartPrefs.userName

    property bool showPw: false
    property bool wrong: false
    property real leaving: 0               // 0 … 1: the goodbye
    // where the clock is: the lock's notification stack keeps clear of it (LockScreen)
    readonly property rect clockBox: Qt.rect(0, 0, 0, 0)
    readonly property point fxOrigin: Qt.point(0.5, 0.5)

    component Label: Text {
        color: "#ffffff"
        font.family: root.family
        renderType: Text.QtRendering
    }

    Rectangle {
        anchors.fill: parent
        color: "#16171b"
    }
    Image {
        id: wallpaper
        anchors.fill: parent
        source: root.wall ? "file://" + Wallpapers.display(root.wall) : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(Math.ceil(width * Math.max(1, Screen.devicePixelRatio)), Math.ceil(height * Math.max(1, Screen.devicePixelRatio)))
        asynchronous: true
        onStatusChanged: if (status === Image.Error)
            Wallpapers.fit(root.wall)
    }
    Rectangle {
        anchors.fill: parent
        opacity: 1 - root.leaving
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(0, 0, 0, 0.34)
            }
            GradientStop {
                position: 0.55
                color: Qt.rgba(0, 0, 0, 0.3)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, 0.62)
            }
        }
    }
    // a click anywhere brings the field back (and hurries the unlock)
    MouseArea {
        anchors.fill: parent
        onClicked: {
            root.lockScope.hurry();
            if (root.primary)
                pw.forceActiveFocus();
        }
    }

    // ---- the indicators: plain icons and words, top right ----
    Row {
        visible: Config.lock.indicators
        opacity: 1 - root.leaving
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Math.round(28 * root.s)
        anchors.rightMargin: Math.round(36 * root.s)
        spacing: Math.round(22 * root.s)
        readonly property int lockedFor: Math.floor((root.now.getTime() - root.lockScope.lockedAt) / 60000)
        readonly property int missed: Notifs.history.filter(h => h.time > root.lockScope.lockedAt).length
        Repeater {
            model: [
                {
                    "show": parent.missed > 0,
                    "icon": "bell",
                    "text": String(parent.missed)
                },
                {
                    "show": parent.lockedFor > 0,
                    "icon": "lock",
                    "text": parent.lockedFor + I18n.t(" мин", " min")
                },
                {
                    "show": Niri.layoutShort !== "",
                    "icon": "keyboard",
                    "text": Niri.layoutShort
                },
                {
                    "show": Power.hasBattery,
                    "icon": Power.plugged ? "bolt" : "battery",
                    "text": Power.percent + "%"
                }
            ].filter(i => i.show)
            Row {
                id: ind
                required property var modelData
                spacing: Math.round(7 * root.s)
                MosaicIcon {
                    name: ind.modelData.icon
                    ink: "#ffffff"
                    size: 20 * root.s
                    anchors.verticalCenter: parent.verticalCenter
                }
                Label {
                    text: ind.modelData.text
                    font.pixelSize: Math.round(16 * root.s)
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }
    }

    // ---- the clock, bottom left ----
    Column {
        x: root.margin
        y: root.height - height - Math.round(40 * root.s) - Math.round(24 * root.s * root.leaving)
        opacity: 1 - root.leaving
        Label {
            text: Qt.formatTime(root.now, "HH:mm")
            font.pixelSize: Math.round(112 * root.s)
            font.weight: Font.Light
            lineHeight: 0.92
        }
        Label {
            leftPadding: Math.round(6 * root.s)
            text: Qt.locale(Config.appearance.language === "en" ? "en_US" : "ru_RU").toString(root.now, "dddd, d MMMM")
            font.pixelSize: Math.round(30 * root.s)
        }
    }

    MosaicLockNext {
        opacity: 1 - root.leaving
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: root.margin
        anchors.bottomMargin: Math.round(44 * root.s)
        // a standing screen: no room beside the clock
        visible: root.primary && root.width > root.height && Config.lock.notifs && !StreamMode.onAir
        now: root.now
        s: root.s
        accent: root.accent
    }

    // the card behind the middle: the wallpaper under it, blurred once, and a dark tint
    ClippingRectangle {
        id: glass
        visible: root.primary
        x: Math.round((root.width - width) / 2) + middle.shakeX
        y: middle.y - Math.round(34 * root.k)
        width: Math.min(root.width - 24, field.width + Math.round(88 * root.k))
        height: middle.height + Math.round(50 * root.k)
        radius: 16
        opacity: 1 - root.leaving
        color: "#24262d"
        readonly property int spare: 48      // wallpaper around the card, so the blur's edge is outside it
        ShaderEffectSource {
            id: piece
            visible: false
            width: glass.width + glass.spare * 2
            height: glass.height + glass.spare * 2
            sourceItem: wallpaper
            // where it rests: the shake and the goodbye don't draw it anew
            sourceRect: Qt.rect(Math.round((root.width - glass.width) / 2) - glass.spare, middle.restY - Math.round(34 * root.k) - glass.spare, width, height)
            textureSize: Qt.size(Math.ceil(width / 2), Math.ceil(height / 2))
        }
        MultiEffect {
            x: -glass.spare
            y: -glass.spare
            width: piece.width
            height: piece.height
            source: piece
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 48
            saturation: 0.2
        }
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.07, 0.075, 0.09, 0.5)
        }
    }
    Rectangle {
        visible: glass.visible
        x: glass.x
        y: glass.y
        width: glass.width
        height: glass.height
        radius: glass.radius
        opacity: glass.opacity
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.16)
    }

    // ---- the middle: who, and the field ----
    Column {
        id: middle
        visible: root.primary
        anchors.horizontalCenter: parent.horizontalCenter
        readonly property int restY: Math.round((root.height - height) * 0.46)
        y: restY - Math.round(24 * root.s * root.leaving)
        opacity: 1 - root.leaving
        spacing: 0
        property real shakeX: 0
        transform: Translate {
            x: middle.shakeX
        }

        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(148 * root.k)
            height: width
            radius: width / 2
            color: root.accent
            // a round picture: the corners are cut in the painting, no layer
            Canvas {
                id: face
                anchors.fill: parent
                readonly property string pic: StartPrefs.avatarUrl
                property bool painted: false
                onPicChanged: if (pic !== "")
                    loadImage(pic)
                onWidthChanged: requestPaint()
                onImageLoaded: requestPaint()
                Component.onCompleted: if (pic !== "")
                    loadImage(pic)
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    painted = pic !== "" && isImageLoaded(pic);
                    if (!painted)
                        return;
                    ctx.beginPath();
                    ctx.arc(width / 2, height / 2, width / 2, 0, Math.PI * 2);
                    ctx.clip();
                    const d = ctx.createImageData(pic), side = Math.min(d.width, d.height);
                    ctx.drawImage(pic, (d.width - side) / 2, (d.height - side) / 2, side, side, 0, 0, width, height);
                }
            }
            MosaicIcon {
                visible: !face.painted
                anchors.centerIn: parent
                name: "user"
                ink: root.accentInk
                size: parent.width * 0.5
            }
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: Math.round(16 * root.k)
            bottomPadding: Math.round(22 * root.k)
            text: root.userName
            font.pixelSize: Math.round(30 * root.k)
        }

        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(Math.round(340 * root.k), root.width - 48)
            height: Math.round(46 * root.k)
            radius: 8
            color: root.card
            border.width: root.wrong || pw.activeFocus ? 2 : 1
            border.color: root.wrong ? root.bad : pw.activeFocus ? root.accent : Qt.rgba(1, 1, 1, 0.28)
            Behavior on border.color {
                ColorAnimation {
                    duration: Motion.ms(140)
                }
            }
            TextInput {
                id: pw
                anchors.left: parent.left
                anchors.leftMargin: Math.round(16 * root.k)
                anchors.right: eye.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                color: "#ffffff"
                font.family: root.family
                font.pixelSize: Math.round(18 * root.k)
                echoMode: root.showPw ? TextInput.Normal : TextInput.Password
                passwordCharacter: "●"
                selectionColor: root.accent
                selectedTextColor: root.accentInk
                readOnly: root.lockScope.busy
                focus: root.primary
                clip: true
                renderType: Text.QtRendering
                property int before: 0
                onTextEdited: {
                    root.wrong = false;
                    root.lockScope.typed(text.length, text.length > before);
                    before = text.length;
                }
                onAccepted: root.lockScope.submit(text)
                Keys.onPressed: e => {
                    root.lockScope.hurry();
                    if (e.key === Qt.Key_Escape) {
                        if (root.preview)
                            Shell.lockPreview = false;
                        else
                            root.clearField();
                        e.accepted = true;
                    }
                }
            }
            Label {
                anchors.left: pw.left
                anchors.verticalCenter: parent.verticalCenter
                visible: pw.text.length === 0
                text: I18n.t("Пароль", "Password")
                color: Qt.rgba(1, 1, 1, 0.66)
                font.pixelSize: Math.round(18 * root.k)
            }
            MosaicIcon {
                id: eye
                ink: "#ffffff"
                visible: pw.text.length > 0
                anchors.right: go.left
                anchors.rightMargin: Math.round(10 * root.k)
                anchors.verticalCenter: parent.verticalCenter
                name: root.showPw ? "eye-off" : "eye"
                size: 20 * root.k
                opacity: eyeMouse.containsMouse ? 1 : 0.75
                MouseArea {
                    id: eyeMouse
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.showPw = !root.showPw;
                        pw.forceActiveFocus();
                    }
                }
            }
            Rectangle {
                id: go
                anchors.right: parent.right
                anchors.rightMargin: Math.round(6 * root.k)
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height - Math.round(12 * root.k)
                width: height
                radius: 6
                opacity: root.lockScope.busy ? 0.6 : 1
                color: goMouse.pressed ? Qt.darker(root.accent, 1.15) : goMouse.containsMouse ? Qt.lighter(root.accent, 1.1) : root.accent
                MosaicIcon {
                    anchors.centerIn: parent
                    name: "arrowRight"
                    ink: root.accentInk
                    size: 20 * root.k
                }
                MouseArea {
                    id: goMouse
                    anchors.fill: parent
                    enabled: !root.lockScope.busy
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.lockScope.submit(pw.text)
                }
            }
        }
        // one line, always there: the answer, Caps Lock, the finger reader
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: Math.round(12 * root.k)
            text: root.lockScope.busy && !root.lockScope.unlocking ? I18n.t("Проверяю…", "Checking…") : root.wrong ? I18n.t("Неверный пароль", "Wrong password") : root.lockScope.caps ? I18n.t("Включён Caps Lock", "Caps Lock is on") : root.lockScope.fingerOn ? I18n.t("или приложите палец", "or touch the reader") : " "
            color: root.wrong ? root.bad : "#ffffff"
            font.pixelSize: Math.round(16 * root.k)
        }
    }

    // ---- what the answer does ----
    function clearField() {
        pw.text = "";
        pw.before = 0;
        pw.forceActiveFocus();
    }
    SequentialAnimation {
        id: shakeAnim
        loops: 2
        NumberAnimation {
            target: middle
            property: "shakeX"
            to: -7
            duration: Motion.ms(45)
        }
        NumberAnimation {
            target: middle
            property: "shakeX"
            to: 7
            duration: Motion.ms(70)
        }
        NumberAnimation {
            target: middle
            property: "shakeX"
            to: 0
            duration: Motion.ms(45)
        }
    }
    NumberAnimation {
        id: goodbye
        target: root
        property: "leaving"
        from: 0
        to: 1
        duration: Motion.ms(220)
        easing.type: Easing.InCubic
    }

    // `mephistoos lockPreviewTry <text>`: types it in, key by key, then presses Enter
    Timer {
        id: demoKeys
        interval: 85
        repeat: true
        property string pending: ""
        onTriggered: {
            if (pending === "") {
                stop();
                root.lockScope.submit(pw.text);
                return;
            }
            pw.text += pending[0];
            pending = pending.slice(1);
        }
    }
    Connections {
        target: root.lockScope
        function onRelayKey(text, key) {
            if (!root.primary)
                return;
            root.lockScope.hurry();
            if (key === Qt.Key_Return || key === Qt.Key_Enter)
                root.lockScope.submit(pw.text);
            else if (key === Qt.Key_Backspace)
                pw.text = pw.text.slice(0, -1);
            else if (key === Qt.Key_Escape)
                root.clearField();
            else if (text.length === 1 && text >= " ") {
                root.wrong = false;
                pw.text += text;
            }
        }
        function onDemo(text) {
            if (!root.primary)
                return;
            root.wrong = false;
            root.clearField();
            demoKeys.pending = text;
            demoKeys.restart();
        }
        function onShake() {
            root.wrong = true;
            if (root.reactions)
                shakeAnim.restart();
            root.clearField();
        }
        function onSuccess() {
            if (Motion.still)
                return;
            goodbye.restart();
            root.lockScope.hold = Math.max(root.lockScope.hold, 240);
        }
        function onUnlockingChanged() {
            if (!root.lockScope.unlocking)
                root.leaving = 0;
        }
    }
    // again once the surface is up: asked for while it is built, the focus is lost on a real lock
    Timer {
        interval: 300
        running: root.primary
        onTriggered: if (root.primary)
            pw.forceActiveFocus()
    }
    Component.onCompleted: if (primary)
        pw.forceActiveFocus()
}
