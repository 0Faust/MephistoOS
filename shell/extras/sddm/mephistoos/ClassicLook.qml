import QtQuick

// MephistoOS Classic 16-bit SDDM Login Screen — Cozy Night Desk edition:
// Hand-crafted in Pixelorama (CRT monitor, warm desk lamp, steaming coffee mug,
// floppy disk, potted succulent, and an animated reactive pixel cat perched on top).
Item {
    id: root

    property bool primary: true
    readonly property int u: g.u
    readonly property int s: Math.max(2, Math.min(4, Math.floor(Math.min((width - 40) / 240, (height - 200) / 160))))

    property real enterProgress: 0
    property real shakeX: 0
    property real errorFlash: 0
    property real unlockBloom: 0
    property bool angryHold: false
    property string errorText: ""

    readonly property string catSprite: {
        if (root.unlockBloom > 0.05 || g.live)
            return "cat_happy.png";
        if (root.angryHold || root.errorFlash > 0.05)
            return "cat_angry.png";
        if (pw.text.length > 0 || g.busy)
            return "cat_alert.png";
        return (Math.floor(g.secs * 1.35) % 2 === 0) ? "cat_sleep_0.png" : "cat_sleep_1.png";
    }

    readonly property int steamFrame: Math.floor(g.secs * 3.8) % 4

    function art(name) {
        return Qt.resolvedUrl("assets/classic/" + name);
    }

    function powerArt(icon) {
        if (icon === "moon")
            return art("power_suspend.png");
        if (icon === "refresh")
            return art("power_reboot.png");
        return art("power_off.png");
    }

    function trySubmit() {
        if (g.busy || g.live)
            return;
        root.errorText = "";
        g.submit(pw.text);
    }

    Component.onCompleted: {
        enterAnim.start();
        if (root.primary)
            pw.forceActiveFocus();
    }

    onPrimaryChanged: {
        if (primary)
            pw.forceActiveFocus();
    }

    Greeter {
        id: g
        screenW: root.width
        screenH: root.height
        onFailed: {
            pw.text = "";
            root.angryHold = true;
            angryTimer.restart();
            root.errorText = g.fails > 1
                ? g.t("НЕВЕРНЫЙ ПАРОЛЬ (" + g.fails + ")", "WRONG PASSWORD (" + g.fails + ")")
                : g.t("НЕВЕРНЫЙ ПАРОЛЬ", "WRONG PASSWORD");
            shakeAnim.restart();
            flashAnim.restart();
            wall.ring(deskStage, g.pal.danger, 0.85);
            if (root.primary)
                pw.forceActiveFocus();
        }
        onSucceeded: {
            root.angryHold = false;
            root.errorText = "";
            wall.ring(deskStage, g.pal.accent2, 0.9);
            unlockAnim.restart();
        }
    }

    Timer {
        id: angryTimer
        interval: 1800
        onTriggered: root.angryHold = false
    }

    NumberAnimation {
        id: enterAnim
        target: root
        property: "enterProgress"
        from: 0
        to: 1
        duration: 480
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
        id: flashAnim
        NumberAnimation { target: root; property: "errorFlash"; to: 1; duration: 75; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "errorFlash"; to: 0; duration: 520; easing.type: Easing.OutCubic }
    }

    NumberAnimation {
        id: unlockAnim
        target: root
        property: "unlockBloom"
        from: 0
        to: 1
        duration: 420
        easing.type: Easing.OutCubic
    }

    // ---- Wallpaper + cozy night scrim ----
    Wall {
        id: wall
        g: g
        block: g.conf("pixelate", "true") === "true" ? root.u * 4 : 1
        line: root.u
        tint: g.pal.desk
        tintAmount: 0.24
        anchors.fill: parent
    }

    Rectangle {
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(g.pal.desk.r, g.pal.desk.g, g.pal.desk.b, 0.54) }
            GradientStop { position: 0.5; color: Qt.rgba(g.pal.desk.r, g.pal.desk.g, g.pal.desk.b, 0.34) }
            GradientStop { position: 1.0; color: Qt.rgba(g.pal.desk.r, g.pal.desk.g, g.pal.desk.b, 0.72) }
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
                x: Math.round(((sx + g.secs * speed * 0.04) % 1.0) * root.width)
                y: Math.round(((sy - g.secs * speed + 100.0) % 1.0) * root.height)
                width: pxSize
                height: pxSize
                color: index % 4 === 0 ? g.pal.accent3 : index % 2 === 0 ? g.pal.accent2 : g.pal.text
                opacity: (0.14 + 0.44 * (0.5 + 0.5 * Math.sin(g.secs * (1.2 + (index % 4) * 0.35) + phase))) * root.enterProgress
            }
        }
    }

    // ---- Secondary monitor ----
    Column {
        visible: !root.primary
        spacing: 6 * root.u
        opacity: root.enterProgress
        anchors.centerIn: parent

        Text {
            text: g.clockText(true)
            color: g.pal.text
            style: Text.Outline
            styleColor: g.pal.edge
            anchors.horizontalCenter: parent.horizontalCenter
            font {
                family: g.titleFont
                pixelSize: g.titlePx(54)
                bold: true
            }
        }

        Text {
            text: g.dateText() + " · " + g.greeting
            color: g.pal.textDim
            font.family: g.bodyFont
            font.pixelSize: g.bodyPx(14)
            style: Text.Outline
            styleColor: g.pal.edge
            anchors.horizontalCenter: parent.horizontalCenter
        }
    }

    MouseArea {
        visible: root.primary
        anchors.fill: parent
        onClicked: pw.forceActiveFocus()
    }

    // ---- Primary monitor: Hero clock + Pixelorama 16-bit Cozy Desk Stage + Power Dock ----
    Column {
        visible: root.primary
        spacing: 26 * root.u
        opacity: root.enterProgress * (1.0 - root.unlockBloom * 0.65)
        scale: 1.0 + root.unlockBloom * 0.04
        anchors.centerIn: parent
        anchors.verticalCenterOffset: Math.round((1.0 - root.enterProgress) * 18 * root.u - root.unlockBloom * 14 * root.u)

        Column {
            spacing: 2 * root.u
            anchors.horizontalCenter: parent.horizontalCenter

            Text {
                text: g.clockText(true)
                color: g.pal.text
                style: Text.Outline
                styleColor: g.pal.edge
                anchors.horizontalCenter: parent.horizontalCenter
                font {
                    family: g.titleFont
                    pixelSize: g.titlePx(45)
                    bold: true
                }
            }

            Text {
                text: "— " + g.dateText() + " · " + g.greeting + " —"
                color: g.pal.textDim
                font.family: g.bodyFont
                font.pixelSize: g.bodyPx(13)
                style: Text.Outline
                styleColor: g.pal.edge
                anchors.horizontalCenter: parent.horizontalCenter
            }
        }

        Item {
            id: deskStage
            width: 240 * root.s
            height: 136 * root.s
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.horizontalCenterOffset: Math.round(root.shakeX)

            // Layered soft warm ambient halo from the retro desk lamp
            Item {
                readonly property real flicker: 0.94 + 0.06 * Math.sin(g.secs * 2.4)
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

            // Wallpaper-adaptive CRT phosphor aura
            Rectangle {
                x: 52 * root.s
                y: 8 * root.s
                width: 136 * root.s
                height: 92 * root.s
                radius: 16 * root.s
                color: root.errorFlash > 0.05 ? g.pal.danger : root.unlockBloom > 0.05 ? g.pal.accent2 : g.pal.accent
                opacity: 0.14 + root.errorFlash * 0.22 + root.unlockBloom * 0.35
            }

            // ---- LIVE CRT MONITOR SCREEN (exact 104x60 cutout at x=68, y=22) ----
            Item {
                id: crtScreen
                x: 68 * root.s
                y: 22 * root.s
                width: 104 * root.s
                height: 60 * root.s
                clip: true

                Rectangle {
                    color: g.pal.sunken
                    anchors.fill: parent
                }

                Rectangle {
                    color: root.errorFlash > 0.05 ? g.pal.danger : root.unlockBloom > 0.05 ? g.pal.accent2 : g.pal.accent
                    opacity: 0.07 + root.errorFlash * 0.24 + root.unlockBloom * 0.30
                    anchors.fill: parent
                }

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

                Column {
                    spacing: 4 * root.s
                    anchors {
                        fill: parent
                        leftMargin: 6 * root.s
                        rightMargin: 6 * root.s
                        topMargin: 5 * root.s
                        bottomMargin: 4 * root.s
                    }

                    // Top CRT header bar (MEPHISTO-OS + CAPS + layout + session chip)
                    Item {
                        width: parent.width
                        height: 8 * root.s

                        Text {
                            text: "> MEPHISTO-OS"
                            color: g.pal.accent
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            font {
                                family: g.titleFont
                                pixelSize: Math.max(9, Math.round(g.titlePx(10) * root.s / 3))
                                bold: true
                            }
                        }

                        Row {
                            spacing: 3 * root.s
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter

                            Text {
                                visible: g.caps
                                text: "[CAPS]"
                                color: g.pal.danger
                                font {
                                    family: g.titleFont
                                    pixelSize: Math.max(9, Math.round(g.titlePx(9) * root.s / 3))
                                    bold: true
                                }
                            }

                            Text {
                                visible: g.layoutShort !== ""
                                text: "[" + g.layoutShort + "]"
                                color: g.pal.textDim
                                font.family: g.titleFont
                                font.pixelSize: Math.max(9, Math.round(g.titlePx(9) * root.s / 3))
                            }

                            Text {
                                visible: g.sessionShown !== ""
                                text: "[" + g.sessionShown + "]"
                                color: sessMa.containsMouse && g.sessionCount > 1 ? g.pal.accent2 : g.pal.textDim
                                font.family: g.bodyFont
                                font.pixelSize: g.bodyPx(11)
                                MouseArea {
                                    id: sessMa
                                    enabled: g.sessionCount > 1
                                    hoverEnabled: true
                                    cursorShape: g.sessionCount > 1 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    anchors.fill: parent
                                    onClicked: {
                                        g.nextSession();
                                        pw.forceActiveFocus();
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        width: parent.width
                        height: Math.max(1, Math.floor(root.s / 2))
                        color: g.pal.accent
                        opacity: 0.32
                    }

                    // User switcher row
                    Row {
                        spacing: 4 * root.s
                        anchors.horizontalCenter: parent.horizontalCenter

                        Text {
                            visible: g.userCount > 1
                            text: "<"
                            color: prevMa.containsMouse ? g.pal.accent : g.pal.textDim
                            font.family: g.titleFont
                            font.pixelSize: g.titlePx(12)
                            anchors.verticalCenter: parent.verticalCenter
                            MouseArea {
                                id: prevMa
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                anchors.fill: parent
                                onClicked: {
                                    g.nextUser(-1);
                                    pw.forceActiveFocus();
                                }
                            }
                        }

                        Text {
                            text: "USER:"
                            color: g.pal.textDim
                            font.family: g.bodyFont
                            font.pixelSize: g.bodyPx(12)
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: g.userShown || g.login || "user"
                            color: g.pal.text
                            anchors.verticalCenter: parent.verticalCenter
                            font {
                                family: g.titleFont
                                pixelSize: g.titlePx(14)
                                bold: true
                            }
                        }

                        Text {
                            visible: g.userCount > 1
                            text: ">"
                            color: nextMa.containsMouse ? g.pal.accent : g.pal.textDim
                            font.family: g.titleFont
                            font.pixelSize: g.titlePx(12)
                            anchors.verticalCenter: parent.verticalCenter
                            MouseArea {
                                id: nextMa
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                anchors.fill: parent
                                onClicked: {
                                    g.nextUser(1);
                                    pw.forceActiveFocus();
                                }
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
                            border.color: root.errorFlash > 0.05 ? g.pal.danger : root.unlockBloom > 0.05 ? g.pal.accent2 : g.pal.accent
                            anchors.fill: parent
                        }

                        TextInput {
                            id: pw
                            echoMode: TextInput.Password
                            focus: root.primary
                            enabled: !g.busy && !g.live
                            opacity: 0
                            anchors.fill: parent
                            onTextEdited: {
                                root.angryHold = false;
                                root.errorText = "";
                                wall.ring(deskStage, g.pal.accent, 0.32);
                            }
                            onAccepted: root.trySubmit()
                            Keys.onEscapePressed: text = ""
                        }

                        Text {
                            id: promptPrefix
                            text: "PASS>"
                            color: g.pal.accent
                            font {
                                family: g.titleFont
                                pixelSize: Math.max(9, g.titlePx(9))
                                bold: true
                            }
                            anchors {
                                left: parent.left
                                leftMargin: 3 * root.s
                                verticalCenter: parent.verticalCenter
                            }
                        }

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
                                        color: g.pal.accent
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
                                visible: pw.activeFocus && !g.busy && !g.live
                                width: 2 * root.s
                                height: 6 * root.s
                                color: g.pal.accent2
                                opacity: (Math.floor(g.secs * 2.2) % 2 === 0) ? 0.95 : 0.15
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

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
                                color: enterMa.containsMouse ? g.pal.accent : Qt.rgba(g.pal.accent.r, g.pal.accent.g, g.pal.accent.b, 0.22)
                                anchors.fill: parent
                            }

                            Text {
                                text: "↵"
                                color: enterMa.containsMouse ? g.pal.sunken : g.pal.text
                                anchors.centerIn: parent
                                font {
                                    family: g.titleFont
                                    pixelSize: g.titlePx(10)
                                    bold: true
                                }
                            }

                            MouseArea {
                                id: enterMa
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                anchors.fill: parent
                                onClicked: root.trySubmit()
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
                            visible: g.busy && !g.live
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
                                color: g.pal.accent
                                x: Math.round((Math.sin(g.secs * 5.0) * 0.5 + 0.5) * (parent.width - width))
                            }
                        }

                        Text {
                            visible: !g.busy || g.live
                            text: root.unlockBloom > 0.05 || g.live
                                ? g.t("ДОСТУП ОТКРЫТ ★", "ACCESS GRANTED ★")
                                : root.errorText !== ""
                                    ? root.errorText
                                    : g.t("введите пароль и Enter", "enter password + Enter")
                            color: root.unlockBloom > 0.05 || g.live
                                ? g.pal.accent2
                                : root.errorText !== ""
                                    ? g.pal.danger
                                    : g.pal.textDim
                            font.family: g.bodyFont
                            font.pixelSize: g.bodyPx(11)
                            elide: Text.ElideRight
                            anchors.centerIn: parent
                        }
                    }
                }

                // Curved CRT glass specular sheen overlay
                Image {
                    source: root.art("crt_glare.png")
                    smooth: false
                    mipmap: false
                    sourceSize.width: 104
                    sourceSize.height: 60
                    anchors.fill: parent
                }
            }

            // ---- WET PIXELS + GODOT 4.8 STUDIO DESK FOREGROUND (day & night) ----
            Image {
                source: root.art((new Date().getHours() >= 7 && new Date().getHours() < 19) ? "desk_scene_day.png" : "desk_scene.png")
                smooth: false
                mipmap: false
                sourceSize.width: 240
                sourceSize.height: 136
                anchors.fill: parent
            }

            // ---- LIVE GLOWING MONITOR POWER LED ----
            Rectangle {
                x: 165 * root.s
                y: 90 * root.s
                width: 4 * root.s
                height: 3 * root.s
                color: {
                    if (root.unlockBloom > 0.05 || g.live)
                        return "#6ef7c8";
                    if (root.errorFlash > 0.05 || root.angryHold)
                        return "#ff4d5e";
                    if (g.busy)
                        return "#ffd166";
                    return "#5ce67e";
                }
                opacity: g.busy ? (0.45 + 0.55 * (Math.floor(g.secs * 6) % 2)) : 0.92
            }

            // ---- 4-FRAME ANIMATED COFFEE STEAM ----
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

            // ---- ANIMATED REACTIVE PIXEL CAT PERCHED ON MONITOR ----
            Image {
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

        // Bottom 16-bit Power Dock
        Row {
            visible: g.power.length > 0
            spacing: 8 * root.u
            anchors.horizontalCenter: parent.horizontalCenter

            Repeater {
                model: g.power
                delegate: Item {
                    id: pwrBtn
                    required property var modelData
                    width: 52 * root.u
                    height: 30 * root.u

                    Rectangle {
                        color: pwrMa.pressed ? g.pal.sunken : pwrMa.containsMouse ? g.pal.faceAlt : g.pal.face
                        anchors.fill: parent
                        anchors.margins: root.u
                    }

                    BorderImage {
                        source: root.art(pwrMa.pressed ? "keycap_pressed.png" : pwrMa.containsMouse ? "keycap_hover.png" : "keycap_idle.png")
                        smooth: false
                        anchors.fill: parent
                        border { left: 4; top: 4; right: 4; bottom: 4 }
                    }

                    Column {
                        spacing: 2 * root.u
                        anchors.centerIn: parent

                        Image {
                            source: root.powerArt(pwrBtn.modelData.icon)
                            width: 16 * root.u
                            height: 16 * root.u
                            smooth: false
                            mipmap: false
                            sourceSize.width: 32
                            sourceSize.height: 32
                            anchors.horizontalCenter: parent.horizontalCenter
                        }

                        Text {
                            text: pwrBtn.modelData.label
                            color: pwrMa.containsMouse ? g.pal.text : g.pal.textDim
                            font.family: g.bodyFont
                            font.pixelSize: g.bodyPx(11)
                            anchors.horizontalCenter: parent.horizontalCenter
                        }
                    }

                    MouseArea {
                        id: pwrMa
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        anchors.fill: parent
                        onClicked: pwrBtn.modelData.run()
                    }
                }
            }
        }
    }
}
