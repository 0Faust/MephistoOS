import QtQuick

// MephistoOS login, the "mephisto" look: the desktop's wallpaper (a dark castle under a blood
// moon) across the whole screen, the edges falling into shadow, slow embers rising and a soft
// glow round the moon. The MephistoOS wordmark sits at the top, then a big pixel clock and the
// date, then a dark login panel in the system's own colours: the user, a password field, the
// "Sign in" button and the mistake when the password is wrong. Power is a compact row of
// buttons. Other screens: the wallpaper, the wordmark, the clock and the date.
// Its own colours: blood red, charcoal, bone and gold.
Item {
    id: root

    property bool primary: true
    readonly property int u: g.u
    readonly property bool portrait: g.portrait
    readonly property int m: root.u * (portrait ? 16 : 34)

    // blood, charcoal, bone and gold
    readonly property color blood: "#9a1521"
    readonly property color bloodHot: "#d92c31"
    readonly property color ember: "#e86a33"
    readonly property color gold: "#d8b36a"
    readonly property color bone: "#f2e6d0"
    readonly property color ash: "#9c8d80"
    readonly property color coal: "#0b0809"
    readonly property color panel: "#171214"
    readonly property color panelHi: "#2a2022"
    readonly property color edge: "#050304"

    Greeter {
        id: g
        screenW: root.width
        screenH: root.height
    }

    Wall {
        id: wall
        anchors.fill: parent
        g: g
        block: 1
        line: 0
        tint: root.blood
        tintAmount: 0.06
    }

    // the edges fall into the dark
    Canvas {
        id: vignette
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, h = height;
            const grad = ctx.createRadialGradient(w * 0.5, h * 0.46, Math.min(w, h) * 0.16, w * 0.5, h * 0.48, Math.max(w, h) * 0.72);
            grad.addColorStop(0, "rgba(0, 0, 0, 0)");
            grad.addColorStop(0.55, "rgba(0, 0, 0, 0.22)");
            grad.addColorStop(0.82, "rgba(0, 0, 0, 0.62)");
            grad.addColorStop(1, "rgba(0, 0, 0, 0.9)");
            ctx.fillStyle = grad;
            ctx.fillRect(0, 0, w, h);
        }
    }

    // the soft, slow glow of the blood moon
    Canvas {
        id: moonGlow
        width: root.u * 420
        height: width
        x: (root.portrait ? root.width * 0.72 : root.width * 0.76) - width / 2
        y: root.height * 0.24 - height / 2
        opacity: 0.42
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const r = width / 2;
            const grad = ctx.createRadialGradient(r, r, r * 0.12, r, r, r);
            grad.addColorStop(0, "rgba(217, 44, 49, 0.5)");
            grad.addColorStop(0.38, "rgba(154, 21, 33, 0.26)");
            grad.addColorStop(1, "rgba(154, 21, 33, 0)");
            ctx.fillStyle = grad;
            ctx.fillRect(0, 0, width, height);
        }
        SequentialAnimation {
            loops: Animation.Infinite
            running: true
            NumberAnimation {
                target: moonGlow
                property: "opacity"
                to: 0.72
                duration: 5200
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                target: moonGlow
                property: "opacity"
                to: 0.42
                duration: 5200
                easing.type: Easing.InOutSine
            }
        }
    }

    // slow embers and ash rising from the bottom
    Repeater {
        model: root.portrait ? 22 : 32
        Rectangle {
            id: ember
            required property int index
            readonly property real speed: 9 + (index * 7) % 22
            readonly property real phase: (index * 0.173 + 0.07) % 1
            readonly property real span: root.height + root.u * 80
            width: root.u * (1 + index % 3)
            height: width
            color: index % 5 === 0 ? root.gold : index % 3 === 0 ? root.bloodHot : root.ember
            opacity: 0.22 + (index % 4) * 0.14 + 0.12 * Math.abs(Math.sin(g.secs * 0.9 + index * 1.3))
            x: Math.round((phase * root.width + Math.sin(g.secs * 0.35 + index * 1.7) * root.u * 14) / root.u) * root.u
            y: Math.round((root.height + root.u * 40 - ((g.secs * speed * root.u + index * 97) % span)) / root.u) * root.u
        }
    }

    // ---- the wordmark, at the top ----
    Column {
        id: topMark
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.u * (root.portrait ? 42 : 30)
        spacing: root.u * 2
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.u * 4
            PixelIcon {
                name: "sparkleStar"
                pixel: root.u
                ink: root.edge
                fill: root.gold
                light: root.bone
                anchors.verticalCenter: parent.verticalCenter
            }
            Text {
                text: "MephistoOS"
                color: root.bone
                style: Text.Outline
                styleColor: root.coal
                font.family: g.titleFont
                font.pixelSize: g.titlePx(root.portrait ? 27 : 36)
                font.bold: true
                renderType: Text.NativeRendering
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.u * (root.portrait ? 90 : 120)
            height: Math.max(1, Math.round(root.u / 2))
            color: root.blood
        }
    }

    // ---- the main screen: clock, date, login panel ----
    Column {
        id: center
        objectName: "center"
        visible: root.primary
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.portrait ? Math.round(root.height * 0.16) : Math.round((root.height - height) / 2) + root.u * 14
        spacing: root.u * 6

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: g.clockText(false)
            color: root.bone
            style: Text.Outline
            styleColor: root.coal
            font.family: g.titleFont
            font.pixelSize: g.titlePx(root.portrait ? 96 : 126)
            renderType: Text.NativeRendering
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: g.dateText()
            color: root.gold
            style: Text.Outline
            styleColor: root.coal
            font.family: g.titleFont
            font.pixelSize: g.titlePx(root.portrait ? 18 : 24)
            renderType: Text.NativeRendering
        }

        Rectangle {
            id: panel
            objectName: "login"
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(root.u * (root.portrait ? 260 : 230), root.width - root.m * 2)
            height: form.implicitHeight + root.u * 20
            color: root.panel
            border.width: root.u
            border.color: root.edge
            property real shakeX: 0
            transform: Translate {
                x: panel.shakeX
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: root.u
                color: "transparent"
                border.width: Math.max(1, Math.round(root.u / 2))
                border.color: root.panelHi
            }

            Column {
                id: form
                x: root.u * 10
                y: root.u * 10
                width: parent.width - root.u * 20
                spacing: root.u * 5

                Row {
                    width: parent.width
                    spacing: root.u * 3
                    PixelIcon {
                        name: "lock"
                        pixel: root.u
                        ink: root.edge
                        fill: root.gold
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: g.t("ВХОД В СИСТЕМУ", "SIGN IN")
                        color: root.gold
                        font.family: g.titleFont
                        font.pixelSize: g.titlePx(15)
                        font.bold: true
                        renderType: Text.NativeRendering
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                Rectangle {
                    width: parent.width
                    height: Math.max(1, Math.round(root.u / 2))
                    color: root.panelHi
                }

                // who: the avatar, the name, arrows for another user
                Row {
                    width: parent.width
                    spacing: root.u * 4
                    Rectangle {
                        width: root.u * 18
                        height: width
                        color: root.coal
                        border.width: root.u
                        border.color: root.edge
                        Image {
                            id: face
                            anchors.fill: parent
                            anchors.margins: Math.max(1, Math.round(root.u / 2))
                            source: g.userFace
                            fillMode: Image.PreserveAspectCrop
                            visible: status === Image.Ready
                            smooth: false
                        }
                        Text {
                            visible: face.status !== Image.Ready
                            anchors.centerIn: parent
                            text: g.userShown ? String(g.userShown).charAt(0).toUpperCase() : "?"
                            color: root.gold
                            font.family: g.titleFont
                            font.pixelSize: g.titlePx(18)
                            renderType: Text.NativeRendering
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.u
                        Text {
                            text: g.t("пользователь", "user")
                            color: root.ash
                            font.family: g.bodyFont
                            font.pixelSize: g.bodyPx(13)
                            renderType: Text.NativeRendering
                        }
                        Row {
                            spacing: root.u * 3
                            Text {
                                text: g.userShown
                                color: root.bone
                                font.family: g.titleFont
                                font.pixelSize: g.titlePx(18)
                                renderType: Text.NativeRendering
                                MouseArea {
                                    anchors.fill: parent
                                    enabled: g.userCount > 1
                                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                    onClicked: {
                                        g.nextUser(1);
                                        pw.forceActiveFocus();
                                    }
                                }
                            }
                            Repeater {
                                model: g.userCount > 1 ? [-1, 1] : []
                                Rectangle {
                                    required property int modelData
                                    width: root.u * 10
                                    height: width
                                    color: um.containsMouse ? root.blood : root.panelHi
                                    border.width: Math.max(1, Math.round(root.u / 2))
                                    border.color: root.edge
                                    anchors.verticalCenter: parent.verticalCenter
                                    PixelIcon {
                                        anchors.centerIn: parent
                                        name: modelData < 0 ? "arrowLeft" : "arrowRight"
                                        pixel: Math.max(1, Math.round(root.u / 2))
                                        ink: root.bone
                                        fill: root.bone
                                    }
                                    MouseArea {
                                        id: um
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            g.nextUser(modelData);
                                            pw.forceActiveFocus();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // the password
                Rectangle {
                    id: field
                    width: parent.width
                    height: root.u * 20
                    color: root.coal
                    border.width: root.u
                    border.color: g.fails > 0 && breakTimer.running ? root.bloodHot : pw.activeFocus ? root.gold : root.edge
                    PixelIcon {
                        id: lockIcon
                        x: root.u * 4
                        anchors.verticalCenter: parent.verticalCenter
                        name: "lock"
                        pixel: root.u
                        ink: root.edge
                        fill: root.gold
                    }
                    TextInput {
                        id: pw
                        objectName: "password"
                        anchors.left: lockIcon.right
                        anchors.leftMargin: root.u * 4
                        anchors.right: parent.right
                        anchors.rightMargin: root.u * 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.bone
                        font.family: g.bodyFont
                        font.pixelSize: g.bodyPx(18)
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        selectionColor: root.blood
                        selectedTextColor: root.bone
                        readOnly: g.busy
                        focus: true
                        clip: true
                        renderType: Text.NativeRendering
                        onAccepted: g.submit(text)
                        Keys.onPressed: e => {
                            if (e.key === Qt.Key_Escape) {
                                text = "";
                                e.accepted = true;
                            } else if (e.key === Qt.Key_Up) {
                                g.nextUser(-1);
                                e.accepted = true;
                            } else if (e.key === Qt.Key_Down) {
                                g.nextUser(1);
                                e.accepted = true;
                            }
                        }
                    }
                    Text {
                        anchors.left: pw.left
                        anchors.verticalCenter: parent.verticalCenter
                        visible: pw.text.length === 0
                        text: g.t("пароль", "password")
                        color: root.ash
                        font.family: g.bodyFont
                        font.pixelSize: g.bodyPx(18)
                        renderType: Text.NativeRendering
                    }
                }

                // the button
                Rectangle {
                    id: go
                    width: parent.width
                    height: root.u * 20
                    color: gm.containsMouse ? root.bloodHot : root.blood
                    border.width: root.u
                    border.color: root.edge
                    opacity: g.busy ? 0.6 : 1
                    Text {
                        anchors.centerIn: parent
                        text: g.busy ? g.t("проверяю…", "checking…") : g.t("Войти", "Sign in")
                        color: root.bone
                        font.family: g.titleFont
                        font.pixelSize: g.titlePx(18)
                        font.bold: true
                        renderType: Text.NativeRendering
                    }
                    MouseArea {
                        id: gm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: g.submit(pw.text)
                    }
                }

                // the mistake (or please wait)
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    visible: text !== ""
                    text: g.busy ? g.t("проверяю…", "checking…") : g.fails > 0 && breakTimer.running ? g.t("Неверный пароль", "Wrong password") : g.live ? g.t("Добро пожаловать", "Welcome") : ""
                    color: g.fails > 0 && breakTimer.running ? root.bloodHot : root.ash
                    font.family: g.bodyFont
                    font.pixelSize: g.bodyPx(13)
                    renderType: Text.NativeRendering
                }

                // the session, the layout, Caps Lock
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: [g.sessionShown + (g.sessionCount > 1 ? " ▸" : ""), g.layoutShort, g.caps ? "CAPS LOCK" : ""].filter(s => s !== "").join("   ·   ")
                    color: root.ash
                    font.family: g.bodyFont
                    font.pixelSize: g.bodyPx(13)
                    renderType: Text.NativeRendering
                    MouseArea {
                        anchors.fill: parent
                        enabled: g.sessionCount > 1
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: {
                            g.nextSession();
                            pw.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }

    Timer {
        id: breakTimer
        interval: 2200
    }

    // ---- power: a compact row of buttons ----
    Row {
        id: power
        visible: root.primary
        x: root.portrait ? root.width - width - root.m : root.width - width - root.u * 14
        y: root.portrait ? root.height - height - root.m : root.u * 14
        spacing: root.u * 3
        Repeater {
            model: g.power
            Rectangle {
                id: pbtn
                required property var modelData
                width: root.u * 15
                height: width
                color: hover.containsMouse ? root.blood : root.panel
                border.width: root.u
                border.color: root.edge
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: Math.max(1, Math.round(root.u / 2))
                    color: "transparent"
                    border.width: Math.max(1, Math.round(root.u / 2))
                    border.color: hover.containsMouse ? root.bloodHot : root.panelHi
                }
                PixelIcon {
                    anchors.centerIn: parent
                    name: pbtn.modelData.icon
                    pixel: root.u
                    ink: root.edge
                    fill: hover.containsMouse ? root.bone : root.gold
                    light: root.bone
                }
                MouseArea {
                    id: hover
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pbtn.modelData.run()
                }
            }
        }
    }

    // ---- the other screens: the clock and the date alone ----
    Column {
        id: camMain
        objectName: "camMain"
        visible: !root.primary
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.portrait ? Math.round(root.height * 0.32) : Math.round((root.height - height) / 2)
        spacing: root.u * 6
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            horizontalAlignment: Text.AlignHCenter
            lineHeight: 0.85
            text: g.clockText(false)
            color: root.bone
            style: Text.Outline
            styleColor: root.coal
            font.family: g.titleFont
            font.pixelSize: g.titlePx(root.portrait ? 126 : 126)
            renderType: Text.NativeRendering
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: g.dateText()
            color: root.gold
            style: Text.Outline
            styleColor: root.coal
            font.family: g.titleFont
            font.pixelSize: g.titlePx(root.portrait ? 18 : 24)
            renderType: Text.NativeRendering
        }
    }

    // ---- what happens ----
    SequentialAnimation {
        id: shake
        loops: 3
        NumberAnimation {
            target: panel
            property: "shakeX"
            to: root.u * 6
            duration: 40
        }
        NumberAnimation {
            target: panel
            property: "shakeX"
            to: -root.u * 6
            duration: 40
        }
        NumberAnimation {
            target: panel
            property: "shakeX"
            to: 0
            duration: 40
        }
    }
    Connections {
        target: g
        function onFailed() {
            shake.restart();
            breakTimer.restart();
            wall.ring(field, root.bloodHot, 1);
            pw.text = "";
            pw.forceActiveFocus();
        }
        function onSucceeded() {
            fade.restart();
        }
    }
    Rectangle {
        id: veil
        anchors.fill: parent
        color: root.coal
        opacity: 0
        NumberAnimation on opacity {
            id: fade
            running: false
            to: 1
            duration: 900
        }
    }

    Timer {
        interval: 300
        running: true
        onTriggered: pw.forceActiveFocus()
    }
    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: pw.forceActiveFocus()
    }
}
