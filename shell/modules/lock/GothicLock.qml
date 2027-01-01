pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import Quickshell
import qs.config
import qs.services
import qs.widgets

// The gothic lock (Settings → Lock → Look: Gothic): the desktop's wallpaper kept sharp under a soft
// vignette, a big serif clock over a filigree divider, a bronze medallion with the portrait whose
// rings answer the password (a golden breath while it is checked, blood-red cracks for a wrong one,
// a warm halo for the right one), one obsidian field and one compact button. No box, no taskbar.
// The same look as the login screen's (extras/sddm/mephistoos/GothicLook.qml), colours of its own.
Item {
    id: root

    required property string screenName
    required property bool primary
    required property var lockScope
    required property date now
    property bool preview: false

    // bronze, ivory and crimson (assets/gothic_login/DESIGN_SYSTEM_V3.md)
    readonly property color cVoid: "#090607"
    readonly property color cObsidian: "#0e0a0b"
    readonly property color cBronzeDark: "#4a372a"
    readonly property color cBronze: "#9a7c52"
    readonly property color cGold: "#d8b580"
    readonly property color cIvory: "#f2e8de"
    readonly property color cAsh: "#baa89d"
    readonly property color cCrimsonBtn: "#5a181e"
    readonly property color cCrimsonHover: "#742129"
    readonly property color cCrimsonPress: "#3d1014"
    readonly property color cMoltenGold: "#f5d28e"
    readonly property color cError: "#e0382e"
    readonly property color cSuccess: "#f0c988"

    readonly property var ws: Niri.activeWorkspace(screenName)
    readonly property string wall: Wallpapers.lockWall(screenName, ws ? ws.idx : 1)
    readonly property bool reactions: Config.lock.reactions && !Motion.still
    readonly property bool compactStage: height < 780 || width < 1100
    readonly property int ringSize: compactStage ? 211 : 264
    readonly property int avatarSize: Math.round(ringSize * 0.625)
    readonly property real boxScale: Math.max(1, Math.round(Theme.u * (Config.lock.size || 1)) / Theme.u)
    readonly property string userName: {
        const n = Quickshell.env("USER") || "user";
        return n.charAt(0).toUpperCase() + n.slice(1);
    }

    // the serif the lock has: the first installed of the wished families
    function pickFamily(list) {
        const have = Qt.fontFamilies();
        for (const f of list)
            if (have.indexOf(f) >= 0)
                return f;
        return list[list.length - 1];
    }
    readonly property string titleFont: pickFamily(["Cinzel", "Noto Serif Display", "Noto Serif", "DejaVu Serif", "serif"])
    readonly property string bodyFont: pickFamily(["Cormorant Garamond", "Noto Serif", "DejaVu Serif", "serif"])

    property bool showPw: false
    property real errorFlash: 0
    property real successBurst: 0
    property real checkBreath: 0.5
    readonly property string authState: lockScope.unlocking ? "success" : errorFlash > 0.01 ? "error" : lockScope.busy ? "checking" : "idle"

    readonly property string assets: Qt.resolvedUrl("../../assets/gothic_login/")
    // where the clock is: the lock's notification stack goes under it (LockScreen)
    readonly property rect clockBox: Qt.rect(stage.x + clockText.x, stage.y + clockText.y, clockText.width, clockText.height)
    // where the unlock's picture grows from: the medallion's middle
    readonly property point fxOrigin: {
        if (!primary || width <= 0 || !medallion.visible)
            return Qt.point(0.5, 0.5);
        const p = medallion.mapToItem(root, medallion.width / 2, medallion.height / 2);
        return Qt.point(p.x / width, p.y / height);
    }

    // ---- the wallpaper, sharp ----
    Rectangle {
        anchors.fill: parent
        color: root.cVoid
    }
    Image {
        anchors.fill: parent
        source: root.wall ? "file://" + Wallpapers.display(root.wall) : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(Math.ceil(width * Math.max(1, Screen.devicePixelRatio)), Math.ceil(height * Math.max(1, Screen.devicePixelRatio)))
        asynchronous: true
        smooth: false
        mipmap: false
        onStatusChanged: if (status === Image.Error)
            Wallpapers.fit(root.wall)
    }
    // a dark veil for the middle's sake (no blur) and the edges falling into shadow
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0.0
                color: Qt.rgba(0.035, 0.02, 0.025, 0.56)
            }
            GradientStop {
                position: 0.28
                color: Qt.rgba(0.04, 0.022, 0.026, 0.24)
            }
            GradientStop {
                position: 0.52
                color: Qt.rgba(0.035, 0.018, 0.022, 0.36)
            }
            GradientStop {
                position: 0.78
                color: Qt.rgba(0.035, 0.018, 0.022, 0.20)
            }
            GradientStop {
                position: 1.0
                color: Qt.rgba(0.02, 0.012, 0.015, 0.72)
            }
        }
    }
    Canvas {
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, h = height;
            const gr = ctx.createRadialGradient(w * 0.5, h * 0.45, Math.min(w, h) * 0.20, w * 0.5, h * 0.48, Math.max(w, h) * 0.76);
            gr.addColorStop(0.0, "rgba(9, 6, 7, 0.0)");
            gr.addColorStop(0.58, "rgba(9, 6, 7, 0.14)");
            gr.addColorStop(1.0, "rgba(4, 3, 4, 0.62)");
            ctx.fillStyle = gr;
            ctx.fillRect(0, 0, w, h);
        }
    }

    // a click anywhere brings the field back (and hurries the unlock)
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        onClicked: {
            root.lockScope.hurry();
            if (root.primary)
                pw.forceActiveFocus();
        }
    }

    LockIndicators {
        visible: Config.lock.indicators
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Theme.u * 10
        lockScope: root.lockScope
        now: root.now
    }

    // ---- the middle ----
    Column {
        id: stage
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(24, Math.round((root.height - height) * (root.primary ? 0.42 : 0.4)))
        spacing: 0

        Text {
            id: clockText
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "HH:mm")
            color: root.cIvory
            font.family: root.titleFont
            font.pixelSize: root.compactStage ? 64 : 84
            font.letterSpacing: 4
            style: Text.Outline
            styleColor: Qt.rgba(0.03, 0.015, 0.02, 0.72)
            renderType: Text.QtRendering
        }
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.compactStage ? 210 : 256
            height: root.compactStage ? 21 : 26
            source: root.assets + "divider_filigree.png"
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
            opacity: 0.78
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: 2
            text: Qt.locale(Config.appearance.language === "en" ? "en_US" : "ru_RU").toString(root.now, "dddd, d MMMM")
            color: root.cAsh
            font.family: root.bodyFont
            font.pixelSize: root.compactStage ? 16 : 18
            font.letterSpacing: 1.5
            style: Text.Outline
            styleColor: Qt.rgba(0.03, 0.015, 0.02, 0.85)
            renderType: Text.QtRendering
        }

        Item {
            width: 1
            height: root.compactStage ? 8 : 14
        }

        // the medallion: the portrait, the bronze ring and the auras of the password's answer
        Item {
            id: medallion
            visible: root.primary
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(root.ringSize * 1.12)
            height: Math.round(root.ringSize * 1.06)

            Canvas {
                anchors.centerIn: parent
                width: Math.round(root.ringSize * 1.32)
                height: width
                opacity: root.authState === "checking" ? 0.56 : root.authState === "success" ? 0.72 : root.authState === "error" ? 0.56 : 0.16
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.ms(280)
                    }
                }
                onWidthChanged: requestPaint()
                Component.onCompleted: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const r = width / 2;
                    const gr = ctx.createRadialGradient(r, r, r * 0.18, r, r, r);
                    gr.addColorStop(0.0, "rgba(216, 181, 128, 0.36)");
                    gr.addColorStop(0.45, "rgba(154, 52, 26, 0.18)");
                    gr.addColorStop(1.0, "rgba(9, 6, 7, 0.0)");
                    ctx.fillStyle = gr;
                    ctx.fillRect(0, 0, width, height);
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: root.avatarSize
                height: width
                radius: width / 2
                color: "#110b0c"
                Image {
                    anchors.fill: parent
                    source: root.assets + "avatar_default.png"
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    mipmap: true
                }
            }
            Image {
                anchors.centerIn: parent
                width: root.ringSize
                height: width
                source: root.assets + "medallion_ring.png"
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }
            // checking: a golden breath on the ring's thorns
            Image {
                anchors.centerIn: parent
                width: root.ringSize
                height: width
                source: root.assets + "aura_checking.png"
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                visible: opacity > 0
                opacity: root.authState === "checking" ? root.checkBreath : 0
                scale: root.authState === "checking" ? 0.992 + root.checkBreath * 0.020 : 1
                Behavior on opacity {
                    NumberAnimation {
                        duration: Motion.ms(220)
                    }
                }
            }
            // a wrong password: blood-red cracks
            Image {
                anchors.centerIn: parent
                width: root.ringSize
                height: width
                source: root.assets + "aura_error.png"
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                visible: opacity > 0
                opacity: root.errorFlash
                scale: 1 + (1 - root.errorFlash) * 0.035
            }
            // the right one: a warm halo
            Image {
                anchors.centerIn: parent
                width: root.ringSize
                height: width
                source: root.assets + "aura_success.png"
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                visible: opacity > 0
                opacity: root.successBurst
                scale: 0.97 + root.successBurst * 0.05
            }
        }

        Item {
            width: 1
            height: root.primary ? 2 : 0
        }

        // ---- the input (shakes a little at a mistake) ----
        Column {
            id: input
            visible: root.primary
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 0
            property real shakeX: 0
            transform: Translate {
                x: input.shakeX
            }

            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.userName
                color: root.cIvory
                font.family: root.titleFont
                font.pixelSize: 22
                font.letterSpacing: 1.5
                style: Text.Outline
                styleColor: Qt.rgba(0.03, 0.015, 0.02, 0.85)
                renderType: Text.QtRendering
            }
            Item {
                width: 1
                height: 14
            }

            Rectangle {
                id: pwBox
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(324, root.width - 56)
                height: 42
                radius: 2
                color: Qt.alpha(root.cObsidian, 0.78)
                border.width: 1
                border.color: root.authState === "error" ? root.cError : root.authState === "success" ? root.cSuccess : root.authState === "checking" ? Qt.alpha(root.cMoltenGold, 0.75) : pw.activeFocus ? Qt.alpha(root.cGold, 0.65) : Qt.alpha(root.cBronzeDark, 0.95)
                Behavior on border.color {
                    ColorAnimation {
                        duration: Motion.ms(180)
                    }
                }
                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 1
                    height: 1
                    color: Qt.alpha(root.cGold, pw.activeFocus ? 0.14 : 0.05)
                }
                Image {
                    id: keyhole
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    source: root.assets + "icon_keyhole.png"
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                    opacity: root.authState === "error" ? 1 : pw.activeFocus ? 0.95 : 0.68
                }
                TextInput {
                    id: pw
                    anchors.left: keyhole.right
                    anchors.leftMargin: 10
                    anchors.right: eye.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.cIvory
                    font.family: root.bodyFont
                    font.pixelSize: 16
                    echoMode: root.showPw ? TextInput.Normal : TextInput.Password
                    passwordCharacter: "◆"
                    selectionColor: root.cCrimsonBtn
                    selectedTextColor: root.cIvory
                    readOnly: root.lockScope.busy
                    focus: root.primary
                    clip: true
                    renderType: Text.QtRendering
                    property int before: 0
                    onTextEdited: {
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
                Text {
                    anchors.left: pw.left
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pw.text.length === 0
                    text: I18n.t("Введите пароль…", "Enter password…")
                    color: Qt.alpha(root.cAsh, 0.45)
                    font.family: root.bodyFont
                    font.pixelSize: 15
                    renderType: Text.QtRendering
                }
                Item {
                    id: eye
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28
                    Image {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        source: root.assets + (root.showPw ? "icon_eye_open.png" : "icon_eye_closed.png")
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        opacity: eyeMouse.containsMouse ? 1 : 0.72
                    }
                    MouseArea {
                        id: eyeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.showPw = !root.showPw;
                            pw.forceActiveFocus();
                        }
                    }
                }
            }
            Item {
                width: 1
                height: 14
            }

            // one compact button
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 152
                height: 36
                radius: 2
                opacity: root.lockScope.busy ? 0.78 : 1
                color: go.pressed ? root.cCrimsonPress : go.containsMouse ? root.cCrimsonHover : root.cCrimsonBtn
                border.width: 1
                border.color: go.containsMouse ? root.cGold : Qt.alpha(root.cBronze, 0.85)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: 1
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha(root.cGold, go.containsMouse ? 0.25 : 0.12)
                }
                Text {
                    anchors.centerIn: parent
                    text: root.lockScope.busy ? I18n.t("Проверка…", "Checking…") : I18n.t("Разблокировать", "Unlock")
                    color: go.containsMouse ? "#fff2cf" : root.cIvory
                    font.family: root.titleFont
                    font.pixelSize: 15
                    font.letterSpacing: 1.2
                    renderType: Text.QtRendering
                }
                MouseArea {
                    id: go
                    anchors.fill: parent
                    enabled: !root.lockScope.busy
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.lockScope.submit(pw.text)
                }
            }
            Item {
                width: 1
                height: 12
            }
            // a fixed line: the answer and the Caps Lock
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 340
                height: 22
                Text {
                    anchors.centerIn: parent
                    text: root.authState === "checking" ? I18n.t("Проверка…", "Verifying…") : root.authState === "success" ? I18n.t("Добро пожаловать", "Welcome") : root.authState === "error" ? I18n.t("Неверный пароль", "Wrong password") : root.lockScope.caps ? I18n.t("включён Caps Lock", "Caps Lock is on") : root.lockScope.fingerOn ? I18n.t("или приложите палец", "or touch the reader") : ""
                    color: root.authState === "error" ? "#ff7a75" : root.authState === "success" ? root.cMoltenGold : root.lockScope.caps ? root.cMoltenGold : root.cAsh
                    font.family: root.bodyFont
                    font.pixelSize: 15
                    renderType: Text.QtRendering
                }
            }
        }
    }

    // ---- what the answer does ----
    function clearField() {
        pw.text = "";
        pw.before = 0;
        pw.forceActiveFocus();
    }
    NumberAnimation {
        id: errorAnim
        target: root
        property: "errorFlash"
        from: 1
        to: 0
        duration: Motion.ms(1100)
        easing.type: Easing.OutCubic
    }
    SequentialAnimation {
        id: shakeAnim
        NumberAnimation {
            target: input
            property: "shakeX"
            to: -5
            duration: Motion.ms(45)
        }
        NumberAnimation {
            target: input
            property: "shakeX"
            to: 5
            duration: Motion.ms(45)
        }
        NumberAnimation {
            target: input
            property: "shakeX"
            to: -4
            duration: Motion.ms(45)
        }
        NumberAnimation {
            target: input
            property: "shakeX"
            to: 0
            duration: Motion.ms(45)
        }
    }
    NumberAnimation {
        id: successAnim
        target: root
        property: "successBurst"
        from: 0
        to: 1
        duration: Motion.ms(520)
        easing.type: Easing.OutCubic
    }
    // the golden breath: only while a password is being checked
    SequentialAnimation {
        running: root.authState === "checking" && root.reactions && root.visible
        loops: Animation.Infinite
        NumberAnimation {
            target: root
            property: "checkBreath"
            from: 0.45
            to: 1
            duration: 700
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            target: root
            property: "checkBreath"
            from: 1
            to: 0.45
            duration: 700
            easing.type: Easing.InOutSine
        }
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
            else if (text.length === 1 && text >= " ")
                pw.text += text;
        }
        function onDemo(text) {
            if (!root.primary)
                return;
            root.clearField();
            demoKeys.pending = text;
            demoKeys.restart();
        }
        function onShake() {
            if (root.reactions) {
                root.errorFlash = 1;
                errorAnim.restart();
                shakeAnim.restart();
            }
            root.clearField();
        }
        function onSuccess() {
            if (!root.primary || !root.reactions)
                return;
            successAnim.restart();
            root.lockScope.hold = Math.max(root.lockScope.hold, 700);
        }
        function onUnlockingChanged() {
            if (!root.lockScope.unlocking)
                root.successBurst = 0;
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
