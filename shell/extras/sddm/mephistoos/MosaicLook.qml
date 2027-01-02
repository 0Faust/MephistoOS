import QtQuick
import "MosaicIcons.js" as Lines

// MephistoOS login, the Mosaic look: the same screen as the desktop's Mosaic lock
// (modules/lock/MosaicLock.qml). The wallpaper under an even veil, a light clock bottom left,
// a round portrait, the name and one rounded field in the middle; the session, the layout and
// the power buttons bottom right. Other screens: the wallpaper and the clock.
Item {
    id: root

    property bool primary: true
    readonly property int u: g.u
    readonly property real s: Math.max(0.66, Math.min(width, height) / 1080)
    readonly property string family: "Noto Sans"
    function luma(c) {
        return 0.299 * c.r + 0.587 * c.g + 0.114 * c.b;
    }
    readonly property color rawAccent: g.pal.accent
    // the card is dark day and night: a deep day accent is lifted to read on it
    readonly property color accent: luma(rawAccent) < 0.55 ? Qt.tint(rawAccent, "#80ffffff") : rawAccent
    readonly property color accentInk: "#16171b"
    readonly property color bad: "#ff8a80"
    property bool wrong: false
    property bool showPw: false

    component Label: Text {
        color: "#ffffff"
        font.family: root.family
        renderType: Text.QtRendering
    }
    component LineIcon: Image {
        id: li
        property string name: "lock"
        property color ink: "#ffffff"
        property real size: 20
        width: Math.round(size)
        height: width
        sourceSize: Qt.size(width, width)
        source: Lines.url(li.name, String(li.ink), 1.9)
    }

    Greeter {
        id: g
        screenW: root.width
        screenH: root.height
    }
    Wall {
        anchors.fill: parent
        g: g
        block: 1
        line: 0
        fallbackTop: "#2b2f3a"
        fallbackBottom: "#16171b"
    }
    Rectangle {
        anchors.fill: parent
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
    MouseArea {
        anchors.fill: parent
        onClicked: pw.forceActiveFocus()
    }

    // ---- the clock, bottom left (every screen) ----
    Column {
        id: camMain
        objectName: "camMain"
        x: Math.round(56 * root.s)
        // a standing screen has no room beside it for the buttons: above them
        y: root.height - height - Math.round((g.portrait && root.primary ? 120 : 40) * root.s)
        Label {
            text: g.clockText(false)
            font.pixelSize: Math.round(112 * root.s)
            font.weight: Font.Light
            lineHeight: 0.92
        }
        Label {
            leftPadding: Math.round(6 * root.s)
            text: g.dateText()
            font.pixelSize: Math.round(30 * root.s)
        }
    }

    // the card behind the middle, as on the lock
    Rectangle {
        visible: root.primary
        x: Math.round((root.width - width) / 2) + center.shakeX
        y: center.y - Math.round(34 * root.s)
        width: Math.min(root.width - 24, field.width + Math.round(88 * root.s))
        height: center.height + Math.round(50 * root.s)
        radius: 16
        color: Qt.rgba(0.07, 0.075, 0.09, 0.56)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.16)
    }

    // ---- who, and the field ----
    Column {
        id: center
        objectName: "center"
        visible: root.primary
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((root.height - height) * 0.46)
        property real shakeX: 0
        transform: Translate {
            x: center.shakeX
        }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(148 * root.s)
            height: width
            radius: width / 2
            color: root.accent
            Canvas {
                id: face
                anchors.fill: parent
                readonly property string pic: String(g.userFace)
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
            LineIcon {
                visible: !face.painted
                anchors.centerIn: parent
                name: "user"
                ink: root.accentInk
                size: parent.width * 0.5
            }
        }
        // several users: a click goes to the next
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: Math.round(16 * root.s)
            bottomPadding: Math.round(22 * root.s)
            spacing: Math.round(8 * root.s)
            Label {
                id: who
                text: g.userShown
                font.pixelSize: Math.round(30 * root.s)
                MouseArea {
                    anchors.fill: parent
                    enabled: g.userCount > 1
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        g.nextUser(1);
                        pw.text = "";
                        pw.forceActiveFocus();
                    }
                }
            }
            LineIcon {
                visible: g.userCount > 1
                name: "arrowDown"
                size: 22 * root.s
                y: who.y + (who.height - height) / 2
            }
        }
        Rectangle {
            id: field
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(Math.round(340 * root.s), root.width - 48)
            height: Math.round(46 * root.s)
            radius: 8
            color: Qt.rgba(0.07, 0.075, 0.09, 0.66)
            border.width: 2
            border.color: root.wrong ? root.bad : pw.activeFocus ? root.accent : Qt.rgba(1, 1, 1, 0.28)
            TextInput {
                id: pw
                objectName: "password"
                anchors.left: parent.left
                anchors.leftMargin: Math.round(16 * root.s)
                anchors.right: eye.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                color: "#ffffff"
                font.family: root.family
                font.pixelSize: Math.round(18 * root.s)
                echoMode: root.showPw ? TextInput.Normal : TextInput.Password
                passwordCharacter: "●"
                selectionColor: root.accent
                selectedTextColor: root.accentInk
                readOnly: g.busy
                focus: true
                clip: true
                renderType: Text.QtRendering
                onTextEdited: root.wrong = false
                onAccepted: g.submit(text)
                Keys.onPressed: e => {
                    if (e.key === Qt.Key_Escape) {
                        text = "";
                        e.accepted = true;
                    }
                }
            }
            Label {
                anchors.left: pw.left
                anchors.verticalCenter: parent.verticalCenter
                visible: pw.text.length === 0
                text: g.t("Пароль", "Password")
                color: Qt.rgba(1, 1, 1, 0.66)
                font.pixelSize: Math.round(18 * root.s)
            }
            LineIcon {
                id: eye
                visible: pw.text.length > 0
                anchors.right: go.left
                anchors.rightMargin: Math.round(10 * root.s)
                anchors.verticalCenter: parent.verticalCenter
                name: root.showPw ? "eye-off" : "eye"
                size: 20 * root.s
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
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
                anchors.rightMargin: Math.round(6 * root.s)
                anchors.verticalCenter: parent.verticalCenter
                height: parent.height - Math.round(12 * root.s)
                width: height
                radius: 6
                opacity: g.busy ? 0.6 : 1
                color: gm.containsMouse ? Qt.lighter(root.accent, 1.1) : root.accent
                LineIcon {
                    anchors.centerIn: parent
                    name: "arrowRight"
                    ink: root.accentInk
                    size: 20 * root.s
                }
                MouseArea {
                    id: gm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: g.submit(pw.text)
                }
            }
        }
        Label {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: Math.round(12 * root.s)
            text: g.live ? g.t("Добро пожаловать", "Welcome") : g.busy ? g.t("Проверяю…", "Checking…") : root.wrong ? g.t("Неверный пароль", "Wrong password") : g.caps ? g.t("Включён Caps Lock", "Caps Lock is on") : " "
            color: root.wrong ? root.bad : "#ffffff"
            font.pixelSize: Math.round(16 * root.s)
        }
    }

    // ---- the session, the layout, power: bottom right ----
    Row {
        visible: root.primary
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: Math.round(36 * root.s)
        anchors.bottomMargin: Math.round(36 * root.s)
        spacing: Math.round(8 * root.s)
        Repeater {
            model: [
                {
                    "show": g.sessionCount > 0 && g.sessionShown !== "",
                    "icon": "monitor",
                    "label": g.sessionShown,
                    "click": g.sessionCount > 1,
                    "run": () => g.nextSession()
                },
                {
                    "show": g.layoutShort !== "",
                    "icon": "keyboard",
                    "label": g.layoutShort,
                    "click": false,
                    "run": () => {}
                }
            ].filter(b => b.show).concat(g.power.map(p => ({
                            "icon": p.icon,
                            "label": "",
                            "click": true,
                            "run": p.run
                        })))
            Rectangle {
                id: btn
                required property var modelData
                height: Math.round(44 * root.s)
                width: Math.max(height, inner.implicitWidth + Math.round(24 * root.s))
                radius: 8
                color: bm.containsMouse && modelData.click ? Qt.rgba(1, 1, 1, 0.2) : modelData.label === "" ? "transparent" : Qt.rgba(0.07, 0.075, 0.09, 0.5)
                Row {
                    id: inner
                    anchors.centerIn: parent
                    spacing: Math.round(8 * root.s)
                    LineIcon {
                        name: btn.modelData.icon
                        size: 22 * root.s
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Label {
                        visible: text !== ""
                        text: btn.modelData.label
                        font.pixelSize: Math.round(16 * root.s)
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }
                MouseArea {
                    id: bm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: btn.modelData.click ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: {
                        if (btn.modelData.click)
                            btn.modelData.run();
                        pw.forceActiveFocus();
                    }
                }
            }
        }
    }

    // ---- what happens ----
    SequentialAnimation {
        id: shake
        loops: 2
        NumberAnimation {
            target: center
            property: "shakeX"
            to: -7
            duration: 45
        }
        NumberAnimation {
            target: center
            property: "shakeX"
            to: 7
            duration: 70
        }
        NumberAnimation {
            target: center
            property: "shakeX"
            to: 0
            duration: 45
        }
    }
    Connections {
        target: g
        function onFailed() {
            root.wrong = true;
            shake.restart();
            pw.text = "";
            pw.forceActiveFocus();
        }
        function onSucceeded() {
            fade.restart();
        }
    }
    Rectangle {
        anchors.fill: parent
        color: "#000000"
        opacity: 0
        NumberAnimation on opacity {
            id: fade
            running: false
            to: 1
            duration: 600
        }
    }
    Timer {
        interval: 300
        running: true
        onTriggered: pw.forceActiveFocus()
    }
}
