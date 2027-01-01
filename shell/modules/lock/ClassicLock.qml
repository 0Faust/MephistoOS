pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services
import qs.widgets

// MephistoOS Classic 16-bit Lock Screen — Cozy Night Desk edition:
// Hand-crafted in Pixelorama (CRT monitor, warm desk lamp, steaming coffee mug,
// floppy disk, potted succulent, and an animated reactive pixel cat perched on top).
Item {
    id: root

    required property var lockScope
    required property bool primary
    required property date now
    property string screenName: ""
    property bool preview: false
    property bool reactions: true

    readonly property int u: Theme.u
    readonly property int s: Math.max(2, Math.min(4, Math.floor(Math.min((width - 40) / 240, (height - 200) / 160))))
    readonly property int m: Math.max(u * 10, Math.round(Math.min(width, height) * 0.04))

    property real enterProgress: 0
    property real shakeX: 0
    property real errorFlash: 0
    property real successGlow: 0
    property real secs: 0
    property bool angryHold: false

    readonly property string catSprite: {
        if (root.successGlow > 0.05 || root.lockScope.unlocking)
            return "cat_happy.png";
        if (root.angryHold || root.errorFlash > 0.05)
            return "cat_angry.png";
        if (pw.text.length > 0 || root.lockScope.busy)
            return "cat_alert.png";
        return (Math.floor(root.secs * 1.35) % 2 === 0) ? "cat_sleep_0.png" : "cat_sleep_1.png";
    }

    readonly property int steamFrame: Math.floor(root.secs * 3.8) % 4

    function art(name) {
        return Qt.resolvedUrl("../../assets/classic/" + name);
    }

    function clearField() {
        pw.text = "";
        if (root.primary)
            pw.forceActiveFocus();
    }

    function timeText() {
        return Qt.formatTime(root.now, "HH") + (root.now.getSeconds() % 2 ? " " : ":") + Qt.formatTime(root.now, "mm");
    }

    readonly property string wall: Wallpapers.lockWall(root.screenName, 1)
    readonly property string userName: Quickshell.env("USER") || "user"

    function dateText() {
        const isRu = I18n.t("ru", "en") === "ru";
        const loc = Qt.locale(isRu ? "ru_RU" : "en_US");
        return loc.toString(root.now, "dddd, d MMMM");
    }

    function greetingText() {
        const h = root.now.getHours();
        if (h < 5)
            return I18n.t("доброй ночи", "good night");
        if (h < 12)
            return I18n.t("доброе утро", "good morning");
        if (h < 18)
            return I18n.t("добрый день", "good afternoon");
        return I18n.t("добрый вечер", "good evening");
    }

    NumberAnimation on secs {
        from: 0
        to: 3600
        duration: 3600 * 1000
        loops: Animation.Infinite
        running: !Motion.still
    }

    NumberAnimation {
        id: enterAnim
        target: root
        property: "enterProgress"
        from: Motion.still ? 1 : 0
        to: 1
        duration: Motion.still ? 0 : 480
        easing.type: Easing.OutCubic
    }

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: root; property: "shakeX"; to: -9 * root.u; duration: 45; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 8 * root.u; duration: 52; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: -5 * root.u; duration: 52; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 3 * root.u; duration: 48; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 0; duration: 45; easing.type: Easing.OutQuad }
    }

    SequentialAnimation {
        id: errorAnim
        NumberAnimation { target: root; property: "errorFlash"; from: 1; to: 0; duration: 580; easing.type: Easing.OutCubic }
    }

    NumberAnimation {
        id: successAnim
        target: root
        property: "successGlow"
        from: 0
        to: 1
        duration: 420
        easing.type: Easing.OutCubic
    }

    Timer {
        id: angryTimer
        interval: 1800
        onTriggered: root.angryHold = false
    }

    // ---- Background wallpaper + cozy night scrim ----
    Rectangle {
        color: Theme.desk
        anchors.fill: parent
    }

    Image {
        source: root.wall ? "file://" + Wallpapers.display(root.wall) : ""
        sourceSize: Qt.size(Math.max(1, root.width), Math.max(1, root.height))
        fillMode: Image.PreserveAspectCrop
        smooth: !Config.lock.pixelate
        mipmap: false
        asynchronous: true
        anchors.fill: parent
    }

    Rectangle {
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(Theme.desk.r, Theme.desk.g, Theme.desk.b, 0.54) }
            GradientStop { position: 0.5; color: Qt.rgba(Theme.desk.r, Theme.desk.g, Theme.desk.b, 0.34) }
            GradientStop { position: 1.0; color: Qt.rgba(Theme.desk.r, Theme.desk.g, Theme.desk.b, 0.72) }
        }
        anchors.fill: parent
    }

    // ---- 24 twinkling pixel fireflies / starlight motes ----
    Item {
        anchors.fill: parent
        Repeater {
            model: 24
            delegate: Rectangle {
                required property int index
                readonly property real sx: ((index * 73 + 19) % 97) / 97.0
                readonly property real sy: ((index * 41 + 11) % 89) / 89.0
                readonly property real speed: 0.007 + (index % 5) * 0.003
                readonly property real phase: index * 1.37
                readonly property int pxSize: (index % 3 === 0 ? 2 : 1) * root.u
                x: Math.round(((sx + root.secs * speed * 0.04) % 1.0) * root.width)
                y: Math.round(((sy - root.secs * speed + 100.0) % 1.0) * root.height)
                width: pxSize
                height: pxSize
                color: index % 4 === 0 ? Theme.accent3 : index % 2 === 0 ? Theme.accent2 : Theme.text
                opacity: (0.14 + 0.44 * (0.5 + 0.5 * Math.sin(root.secs * (1.2 + (index % 4) * 0.35) + phase))) * root.enterProgress
            }
        }
    }

    // ---- Top-right LockIndicators ----
    LockIndicators {
        lockScope: root.lockScope
        now: root.now
        visible: root.primary && Config.lock.indicators
        anchors {
            top: parent.top
            right: parent.right
            topMargin: root.m
            rightMargin: root.m
        }
    }

    // ---- Secondary monitor: quiet pixel clock & greeting ----
    Column {
        visible: !root.primary
        spacing: 6 * root.u
        opacity: root.enterProgress
        anchors.centerIn: parent

        Text {
            text: root.timeText()
            color: Theme.text
            style: Text.Outline
            styleColor: Theme.edge
            anchors.horizontalCenter: parent.horizontalCenter
            font {
                family: Theme.fontTitle
                pixelSize: Theme.fontPx(54, Theme.fontTitle)
                bold: true
            }
        }

        Text {
            text: root.dateText() + " · " + root.greetingText()
            color: Theme.textDim
            font.family: Theme.fontBody
            font.pixelSize: Theme.fontPx(14, Theme.fontBody)
            style: Text.Outline
            styleColor: Theme.edge
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    // ---- Primary monitor: Hero clock + Pixelorama 16-bit Cozy Desk Stage + Power Dock ----
    Column {
        id: mainStage
        visible: root.primary
        spacing: 26 * root.u
        opacity: root.enterProgress * (1.0 - root.successGlow * 0.25)
        scale: 1.0 + root.successGlow * 0.04
        anchors.centerIn: parent
        anchors.verticalCenterOffset: Math.round((1.0 - root.enterProgress) * 18 * root.u - root.successGlow * 12 * root.u)

        // Hero clock above the desk
        Column {
            spacing: 2 * root.u
            anchors.horizontalCenter: parent.horizontalCenter

            Text {
                text: root.timeText()
                color: Theme.text
                style: Text.Outline
                styleColor: Theme.edge
                anchors.horizontalCenter: parent.horizontalCenter
                font {
                    family: Theme.fontTitle
                    pixelSize: Theme.fontPx(45, Theme.fontTitle)
                    bold: true
                }
            }

            Text {
                text: "— " + root.dateText() + " · " + root.greetingText() + " —"
                color: Theme.textDim
                font.family: Theme.fontBody
                font.pixelSize: Theme.fontPx(13, Theme.fontBody)
                style: Text.Outline
                styleColor: Theme.edge
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }

        // Cozy 16-bit Desk Vignette (240 x 136 native px, scaled by root.s)
        Item {
            id: deskStage
            width: 240 * root.s
            height: 136 * root.s
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: Math.round(root.shakeX)

            // Layered soft warm ambient halo from the retro desk lamp
            Item {
                readonly property real flicker: 0.94 + 0.06 * Math.sin(root.secs * 2.4)
                x: 31 * root.s
                y: 66 * root.s
                Rectangle {
                    width: 84 * root.s
                    height: 76 * root.s
                    radius: 42 * root.s
                    color: "#ffb84d"
                    opacity: 0.05 * parent.flicker
                    anchors.centerIn: parent
                }
                Rectangle {
                    width: 58 * root.s
                    height: 52 * root.s
                    radius: 29 * root.s
                    color: "#ffc766"
                    opacity: 0.07 * parent.flicker
                    anchors.centerIn: parent
                }
                Rectangle {
                    width: 34 * root.s
                    height: 30 * root.s
                    radius: 17 * root.s
                    color: "#ffe099"
                    opacity: 0.10 * parent.flicker
                    anchors.centerIn: parent
                }
            }

            // Soft CRT monitor phosphor aura behind the monitor (adapts to wallpaper accent!)
            Rectangle {
                x: 52 * root.s
                y: 8 * root.s
                width: 136 * root.s
                height: 92 * root.s
                radius: 16 * root.s
                color: root.errorFlash > 0.05 ? Theme.danger : root.successGlow > 0.05 ? Theme.accent2 : Theme.accent
                opacity: 0.14 + root.errorFlash * 0.22 + root.successGlow * 0.35
            }

            // ---- LIVE CRT MONITOR SCREEN (inside exact 104x60 cutout at x=68, y=22) ----
            Item {
                id: crtScreen
                x: 68 * root.s
                y: 22 * root.s
                width: 104 * root.s
                height: 60 * root.s
                clip: true

                // Deep wallpaper-adaptive CRT phosphor background
                Rectangle {
                    color: Theme.sunken
                    anchors.fill: parent
                }

                // Subtle accent phosphor tint
                Rectangle {
                    color: root.errorFlash > 0.05 ? Theme.danger : root.successGlow > 0.05 ? Theme.accent2 : Theme.accent
                    opacity: 0.07 + root.errorFlash * 0.24 + root.successGlow * 0.30
                    anchors.fill: parent
                }

                // Subtle CRT scanlines
                Column {
                    spacing: root.s
                    opacity: 0.16
                    anchors.fill: parent
                    Repeater {
                        model: 30
                        delegate: Rectangle {
                            width: crtScreen.width
                            height: Math.max(1, Math.floor(root.s / 2))
                            color: "#000000"
                        }
                    }
                }

                // Terminal UI inside the CRT screen
                Column {
                    spacing: 4 * root.s
                    anchors {
                        fill: parent
                        leftMargin: 6 * root.s
                        rightMargin: 6 * root.s
                        topMargin: 5 * root.s
                        bottomMargin: 4 * root.s
                    }

                    // Top CRT header bar
                    Item {
                        width: parent.width
                        height: 8 * root.s

                        Text {
                            text: "> MEPHISTO-OS"
                            color: Theme.accent
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            font {
                                family: Theme.fontTitle
                                pixelSize: Theme.fontPx(9, Theme.fontTitle)
                                bold: true
                            }
                        }

                        Row {
                            spacing: 3 * root.s
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                visible: root.lockScope.caps
                                text: "[CAPS]"
                                color: Theme.danger
                                font {
                                    family: Theme.fontTitle
                                    pixelSize: Theme.fontPx(9, Theme.fontTitle)
                                    bold: true
                                }
                            }

                            Text {
                                text: "[" + (Niri.layoutShort || "EN").toUpperCase() + "]"
                                color: Theme.textDim
                                font.family: Theme.fontTitle
                                font.pixelSize: Theme.fontPx(9, Theme.fontTitle)
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: Math.max(1, Math.floor(root.s / 2))
                        color: Theme.accent
                        opacity: 0.32
                    }

                    // User identity line
                    Row {
                        spacing: 4 * root.s
                        anchors.horizontalCenter: parent.horizontalCenter

                        Text {
                            text: "USER:"
                            color: Theme.textDim
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontPx(13, Theme.fontBody)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: root.userName
                            color: Theme.text
                            anchors.verticalCenter: parent.verticalCenter
                            font {
                                family: Theme.fontTitle
                                pixelSize: Theme.fontPx(14, Theme.fontTitle)
                                bold: true
                            }
                        }
                    }

                    // Recessed CRT terminal password prompt
                    Item {
                        id: promptBox
                        width: parent.width
                        height: 14 * root.s

                        Rectangle {
                            color: Qt.rgba(0, 0, 0, 0.38)
                            border.width: Math.max(1, Math.floor(root.s / 2))
                            border.color: root.errorFlash > 0.05 ? Theme.danger : root.successGlow > 0.05 ? Theme.accent2 : Theme.accent
                            anchors.fill: parent
                        }

                        TextInput {
                            id: pw
                            echoMode: TextInput.Password
                            focus: root.primary
                            enabled: !root.lockScope.busy
                            opacity: 0
                            anchors.fill: parent
                            onTextEdited: {
                                root.angryHold = false;
                                root.lockScope.typed(text.length, true);
                            }
                            onAccepted: root.lockScope.submit(text)
                            Keys.onEscapePressed: {
                                if (root.preview)
                                    Shell.lockPreview = false;
                                else
                                    text = "";
                            }
                        }

                        Text {
                            id: promptPrefix
                            text: "PASS>"
                            color: Theme.accent
                            font {
                                family: Theme.fontTitle
                                pixelSize: Theme.fontPx(9, Theme.fontTitle)
                                bold: true
                            }
                            anchors {
                                left: parent.left
                                leftMargin: 3 * root.s
                                verticalCenter: parent.verticalCenter
                            }
                        }

                        // Bouncing pixel pips + blinking block cursor
                        Row {
                            spacing: 2 * root.s
                            clip: true
                            anchors {
                                left: promptPrefix.right
                                leftMargin: 3 * root.s
                                right: enterBtn.left
                                rightMargin: 2 * root.s
                                verticalCenter: parent.verticalCenter
                            }

                            Repeater {
                                model: Math.min(pw.text.length, 16)
                                delegate: Item {
                                    width: 3 * root.s
                                    height: 3 * root.s
                                    anchors.verticalCenter: parent.verticalCenter

                                    Rectangle {
                                        id: pip
                                        color: Theme.accent
                                        scale: 0.2
                                        anchors.fill: parent
                                        Component.onCompleted: pipAnim.start()
                                        NumberAnimation {
                                            id: pipAnim
                                            target: pip
                                            property: "scale"
                                            from: 0.2
                                            to: 1.0
                                            duration: 130
                                            easing.type: Easing.OutBack
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                visible: pw.activeFocus && !root.lockScope.busy && !root.lockScope.unlocking
                                width: 2 * root.s
                                height: 6 * root.s
                                color: Theme.accent2
                                opacity: (Math.floor(root.secs * 2.2) % 2 === 0) ? 0.95 : 0.15
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        // Inline Enter button
                        Item {
                            id: enterBtn
                            width: 12 * root.s
                            height: parent.height - 2 * root.s
                            anchors {
                                right: parent.right
                                rightMargin: root.s
                                verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                color: enterMa.containsMouse ? Theme.accent : Qt.rgba(Theme.accent.r, Theme.accent.g, Theme.accent.b, 0.22)
                                anchors.fill: parent
                            }

                            Text {
                                text: "↵"
                                color: enterMa.containsMouse ? Theme.sunken : Theme.text
                                anchors.centerIn: parent
                                font {
                                    family: Theme.fontTitle
                                    pixelSize: Theme.fontPx(9, Theme.fontTitle)
                                    bold: true
                                }
                            }

                            MouseArea {
                                id: enterMa
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                anchors.fill: parent
                                onClicked: root.lockScope.submit(pw.text)
                            }
                        }

                        MouseArea {
                            cursorShape: Qt.IBeamCursor
                            anchors {
                                fill: parent
                                rightMargin: enterBtn.width + root.s
                            }
                            onClicked: pw.forceActiveFocus()
                        }
                    }

                    // Sweeping CRT loading bar or status line
                    Item {
                        width: parent.width
                        height: 8 * root.s

                        Rectangle {
                            visible: root.lockScope.busy && !root.lockScope.unlocking
                            height: 3 * root.s
                            color: Qt.rgba(0, 0, 0, 0.45)
                            clip: true
                            anchors {
                                left: parent.left
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }

                            Rectangle {
                                width: Math.max(16 * root.s, parent.width * 0.3)
                                height: parent.height
                                color: Theme.accent
                                x: Math.round((Math.sin(root.secs * 5.0) * 0.5 + 0.5) * (parent.width - width))
                            }
                        }

                        Text {
                            visible: !root.lockScope.busy || root.lockScope.unlocking
                            text: root.successGlow > 0.05 || root.lockScope.unlocking
                                ? I18n.t("ДОСТУП ОТКРЫТ ★", "ACCESS GRANTED ★")
                                : root.lockScope.status !== ""
                                    ? root.lockScope.status
                                    : root.preview
                                        ? I18n.t("превью · Esc — закрыть", "preview · Esc to close")
                                        : I18n.t("введите пароль и Enter", "enter password + Enter")
                            color: root.successGlow > 0.05 || root.lockScope.unlocking
                                ? Theme.accent2
                                : root.lockScope.status !== ""
                                    ? Theme.danger
                                    : Theme.textDim
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontPx(13, Theme.fontBody)
                            elide: Text.ElideRight
                            anchors.centerIn: parent
                        }
                    }
                }

                // Curved CRT glass specular sheen overlay (hand-drawn in Pixelorama)
                Image {
                    source: root.art("crt_glare.png")
                    smooth: false
                    mipmap: false
                    sourceSize.width: 104
                    sourceSize.height: 60
                    anchors.fill: parent
                }
            }

            // ---- WET PIXELS + GODOT 4.8 STUDIO DESK FOREGROUND (day & night, transparent CRT cutout) ----
            Image {
                source: root.art(Theme.dark ? "desk_scene.png" : "desk_scene_day.png")
                smooth: false
                mipmap: false
                sourceSize.width: 240
                sourceSize.height: 136
                anchors.fill: parent
            }

            // ---- LIVE GLOWING MONITOR POWER LED (x=165..168, y=90..92) ----
            Rectangle {
                x: 165 * root.s
                y: 90 * root.s
                width: 4 * root.s
                height: 3 * root.s
                color: {
                    if (root.successGlow > 0.05 || root.lockScope.unlocking)
                        return "#6ef7c8";
                    if (root.errorFlash > 0.05 || root.angryHold)
                        return "#ff4d5e";
                    if (root.lockScope.busy)
                        return "#ffd166";
                    return "#5ce67e";
                }
                opacity: root.lockScope.busy ? (0.45 + 0.55 * (Math.floor(root.secs * 6) % 2)) : 0.92
            }

            // ---- 4-FRAME ANIMATED COFFEE STEAM ABOVE THE MUG ----
            Image {
                x: 184 * root.s
                y: 62 * root.s
                width: 24 * root.s
                height: 28 * root.s
                source: root.art("steam_" + root.steamFrame + ".png")
                smooth: false
                mipmap: false
                sourceSize.width: 24
                sourceSize.height: 28
            }

            // ---- ANIMATED REACTIVE PIXEL CAT PERCHED ON TOP OF MONITOR ----
            Image {
                id: catImg
                x: 96 * root.s
                y: -10 * root.s
                width: 48 * root.s
                height: 32 * root.s
                source: root.art(root.catSprite)
                smooth: false
                mipmap: false
                sourceSize.width: 48
                sourceSize.height: 32
            }
        }

        // Bottom 16-bit Power Dock (suspend / reboot / power off)
        Row {
            visible: !root.preview
            spacing: 8 * root.u
            anchors.horizontalCenter: parent.horizontalCenter

            Repeater {
                model: [
                    { "icon": "power_suspend.png", "label": I18n.t("сон", "sleep"), "act": "suspend" },
                    { "icon": "power_reboot.png", "label": I18n.t("перезагрузка", "reboot"), "act": "reboot" },
                    { "icon": "power_off.png", "label": I18n.t("выключение", "power off"), "act": "poweroff" }
                ]
                delegate: Item {
                    id: pBtn
                    required property var modelData
                    width: 52 * root.u
                    height: 30 * root.u

                    Rectangle {
                        color: pMa.pressed ? Theme.sunken : pMa.containsMouse ? Theme.faceAlt : Theme.face
                        anchors.fill: parent
                        anchors.margins: root.u
                    }

                    BorderImage {
                        source: root.art(pMa.pressed ? "keycap_pressed.png" : pMa.containsMouse ? "keycap_hover.png" : "keycap_idle.png")
                        smooth: false
                        anchors.fill: parent
                        border { left: 4; top: 4; right: 4; bottom: 4 }
                    }

                    Column {
                        spacing: 2 * root.u
                        anchors.centerIn: parent

                        Image {
                            source: root.art(pBtn.modelData.icon)
                            width: 16 * root.u
                            height: 16 * root.u
                            smooth: false
                            mipmap: false
                            sourceSize.width: 32
                            sourceSize.height: 32
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        Text {
                            text: pBtn.modelData.label
                            color: pMa.containsMouse ? Theme.text : Theme.textDim
                            font.family: Theme.fontBody
                            font.pixelSize: Theme.fontPx(13, Theme.fontBody)
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                    }

                    MouseArea {
                        id: pMa
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        anchors.fill: parent
                        onClicked: {
                            if (pBtn.modelData.act === "suspend")
                                Quickshell.execDetached(["systemctl", "suspend"]);
                            else if (pBtn.modelData.act === "reboot")
                                Quickshell.execDetached(["systemctl", "reboot"]);
                            else
                                Quickshell.execDetached(["systemctl", "poweroff"]);
                        }
                    }
                }
            }
        }
    }

    // ---- Demo typing & Lock Scope signal wiring ----
    Timer {
        id: demoKeys
        property string pending: ""
        interval: 85
        repeat: true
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
            else if (key === Qt.Key_Escape) {
                if (root.preview)
                    Shell.lockPreview = false;
                else
                    root.clearField();
            } else if (text.length === 1 && text >= " ")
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
            root.angryHold = true;
            angryTimer.restart();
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
            root.angryHold = false;
            root.successGlow = 0;
            successAnim.restart();
            root.lockScope.hold = Math.max(root.lockScope.hold, 520);
        }
        function onUnlockingChanged() {
            if (!root.lockScope.unlocking) {
                root.successGlow = 0;
                root.errorFlash = 0;
            }
        }
    }

    Timer {
        interval: 280
        running: root.primary
        onTriggered: if (root.primary)
            pw.forceActiveFocus()
    }

    MouseArea {
        z: -1
        anchors.fill: parent
        onClicked: {
            root.lockScope.hurry();
            if (root.primary)
                pw.forceActiveFocus();
        }
    }

    Component.onCompleted: {
        enterAnim.restart();
        if (primary)
            pw.forceActiveFocus();
    }
}
