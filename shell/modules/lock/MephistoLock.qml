pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Window
import Quickshell
import qs.config
import qs.services
import qs.widgets

// The MephistoOS lock (Settings → Lock → Look: MephistoOS): the desktop wallpaper under a
// dark vignette and a blood-red moon glow, rising embers, the pixel wordmark at the top, the
// clock and date over a charred iron-and-parchment login panel. The same look as the login
// screen's (extras/sddm/mephistoos/MephistoLook.qml), brought to life in the shell.
Item {
    id: root

    required property string screenName
    required property bool primary
    required property var lockScope
    required property date now
    property bool preview: false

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

    readonly property int u: Math.max(1, Math.round(Math.min(width, height) / 540))
    readonly property bool portrait: height > width * 1.1
    readonly property int m: u * (portrait ? 16 : 34)
    readonly property bool reactions: Config.lock.reactions && !Motion.still
    readonly property var ws: Niri.activeWorkspace(screenName)
    readonly property string wall: Wallpapers.lockWall(screenName, ws ? ws.idx : 1)
    readonly property string userName: {
        const n = Quickshell.env("USER") || "user";
        return n.charAt(0).toUpperCase() + n.slice(1);
    }
    readonly property string userInitial: userName.charAt(0).toUpperCase()

    property real clockSecs: 0
    property real errorFlash: 0
    property real successGlow: 0

    function titlePx(n) {
        return Theme.fontPx(Math.max(1, Math.round(n * root.u / 2)), Theme.fontTitle);
    }
    function bodyPx(n) {
        return Theme.fontPx(Math.max(1, Math.round(n * root.u / 2)), Theme.fontBody);
    }
    function dateText() {
        return I18n.locale.toString(root.now, "dddd, d MMMM");
    }
    function clearField() {
        if (typeof pw === "undefined" || !pw)
            return;
        pw.text = "";
        pw.before = 0;
        if (root.primary)
            pw.forceActiveFocus();
    }

    readonly property rect clockBox: {
        if (!root.primary || !clockLabel || clockLabel.width <= 0)
            return Qt.rect(0, 0, 0, 0);
        const p = clockLabel.mapToItem(root, 0, 0);
        return Qt.rect(p.x, p.y, clockLabel.width, clockLabel.height);
    }
    readonly property point fxOrigin: {
        if (!root.primary || root.width <= 0 || root.height <= 0)
            return Qt.point(0.5, 0.5);
        const p = panel.mapToItem(root, panel.width / 2, panel.height / 2);
        return Qt.point(p.x / root.width, p.y / root.height);
    }

    readonly property string feedback: {
        if (root.lockScope.unlocking)
            return I18n.t("Добро пожаловать", "Welcome");
        if (root.lockScope.busy)
            return I18n.t("проверяю…", "checking…");
        if (root.lockScope.fails > 0 && breakTimer.running)
            return I18n.t("Неверный пароль", "Wrong password");
        if (root.lockScope.status !== "")
            return root.lockScope.status;
        if (root.lockScope.caps)
            return I18n.t("включён Caps Lock", "Caps Lock is on");
        if (root.lockScope.fingerOn)
            return I18n.t("или приложите палец", "or touch the reader");
        return "";
    }
    readonly property bool feedbackError: root.lockScope.fails > 0 && breakTimer.running && !root.lockScope.unlocking

    // slow continuous drift for the embers (independent of the one-second clock tick)
    Timer {
        interval: 50
        repeat: true
        running: !Motion.still
        onTriggered: root.clockSecs += 0.05
    }

    // ---- the wallpaper, kept sharp under a dark veil ----
    Rectangle {
        anchors.fill: parent
        color: root.coal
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
    Rectangle {
        anchors.fill: parent
        color: root.blood
        opacity: 0.08
    }

    Canvas {
        id: vignette
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, h = height;
            const r = Math.min(w, h);
            const grd = ctx.createRadialGradient(w * 0.5, h * 0.46, r * 0.16, w * 0.5, h * 0.48, Math.max(w, h) * 0.72);
            grd.addColorStop(0, "rgba(0,0,0,0)");
            grd.addColorStop(0.55, "rgba(0,0,0,0.22)");
            grd.addColorStop(0.82, "rgba(0,0,0,0.62)");
            grd.addColorStop(1, "rgba(0,0,0,0.9)");
            ctx.fillStyle = grd;
            ctx.fillRect(0, 0, w, h);
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    // ---- the blood moon's glow ----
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
            const grd = ctx.createRadialGradient(r, r, 0, r, r, r);
            grd.addColorStop(0, "rgba(217,44,49,0.5)");
            grd.addColorStop(0.45, "rgba(154,21,33,0.26)");
            grd.addColorStop(1, "rgba(154,21,33,0)");
            ctx.fillStyle = grd;
            ctx.fillRect(0, 0, width, height);
        }
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        SequentialAnimation on opacity {
            running: !Motion.still
            loops: Animation.Infinite
            NumberAnimation {
                to: 0.72
                duration: 5200
                easing.type: Easing.InOutSine
            }
            NumberAnimation {
                to: 0.42
                duration: 5200
                easing.type: Easing.InOutSine
            }
        }
    }

    // ---- embers drifting up ----
    Repeater {
        model: root.portrait ? 22 : 32
        delegate: Rectangle {
            required property int index
            readonly property real speed: 9 + (index * 7) % 22
            readonly property real phase: (index * 0.173 + 0.07) % 1
            readonly property real span: root.height + root.u * 80
            width: root.u * (1 + index % 3)
            height: width
            color: index % 5 === 0 ? root.gold : index % 3 === 0 ? root.bloodHot : root.ember
            opacity: 0.22 + (index % 4) * 0.14 + 0.12 * Math.abs(Math.sin(root.clockSecs * 0.9 + index * 1.3))
            x: Math.round((phase * root.width + Math.sin(root.clockSecs * 0.35 + index * 1.7) * root.u * 14) / root.u) * root.u
            y: Math.round((root.height + root.u * 40 - ((root.clockSecs * speed * root.u + index * 97) % span)) / root.u) * root.u
        }
    }

    // ---- the wordmark, at the top ----
    Column {
        id: topMark
        visible: Config.lock.logo
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.u * (root.portrait ? 42 : 30)
        spacing: root.u * 2
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: root.u * 4
            PxIcon {
                id: markIcon
                name: "sparkleStar"
                pixel: root.u
                ink: root.edge
                fill: root.gold
                fill2: root.bone
                fill3: root.gold
                light: root.bone
                y: Math.round((markText.height - height) / 2)
            }
            Text {
                id: markText
                text: "MephistoOS"
                color: root.bone
                style: Text.Outline
                styleColor: root.coal
                font.family: Theme.fontTitle
                font.pixelSize: root.titlePx(root.portrait ? 27 : 36)
                font.bold: true
                renderType: Text.NativeRendering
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
        visible: root.primary
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.portrait ? Math.round(root.height * 0.16) : Math.round((root.height - height) / 2) + root.u * 14
        spacing: root.u * 6

        Text {
            id: clockLabel
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "HH:mm")
            color: root.bone
            style: Text.Outline
            styleColor: root.coal
            font.family: Theme.fontTitle
            font.pixelSize: root.titlePx(root.portrait ? 96 : 126)
            renderType: Text.NativeRendering
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.dateText()
            color: root.gold
            style: Text.Outline
            styleColor: root.coal
            font.family: Theme.fontTitle
            font.pixelSize: root.titlePx(root.portrait ? 18 : 24)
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
            border.color: root.feedbackError ? root.bloodHot : root.successGlow > 0 ? root.gold : pw.activeFocus ? root.gold : root.edge
            property real shakeX: 0
            transform: Translate {
                x: panel.shakeX
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: root.u
                color: "transparent"
                border.width: Math.max(1, Math.round(root.u / 2))
                border.color: root.feedbackError ? root.bloodHot : root.panelHi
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
                    PxIcon {
                        id: headerIcon
                        name: "lock"
                        pixel: root.u
                        ink: root.edge
                        fill: root.gold
                        light: root.bone
                        y: Math.round((headerText.height - height) / 2)
                    }
                    Text {
                        id: headerText
                        text: I18n.t("ВХОД В СИСТЕМУ", "SIGN IN")
                        color: root.gold
                        font.family: Theme.fontTitle
                        font.pixelSize: root.titlePx(15)
                        font.bold: true
                        renderType: Text.NativeRendering
                    }
                }

                Rectangle {
                    width: parent.width
                    height: Math.max(1, Math.round(root.u / 2))
                    color: root.panelHi
                }

                Row {
                    width: parent.width
                    spacing: root.u * 4
                    Rectangle {
                        width: root.u * 18
                        height: width
                        color: root.coal
                        border.width: root.u
                        border.color: root.edge
                        Text {
                            anchors.centerIn: parent
                            text: root.userInitial
                            color: root.gold
                            font.family: Theme.fontTitle
                            font.pixelSize: root.titlePx(18)
                            font.bold: true
                            renderType: Text.NativeRendering
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: root.u
                        Text {
                            text: I18n.t("пользователь", "user")
                            color: root.ash
                            font.family: Theme.fontBody
                            font.pixelSize: root.bodyPx(13)
                            renderType: Text.NativeRendering
                        }
                        Text {
                            text: root.userName
                            color: root.bone
                            font.family: Theme.fontTitle
                            font.pixelSize: root.titlePx(18)
                            renderType: Text.NativeRendering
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
                    border.color: root.feedbackError ? root.bloodHot : pw.activeFocus ? root.gold : root.edge
                    PxIcon {
                        id: lockIcon
                        name: "lock"
                        pixel: root.u
                        ink: root.edge
                        fill: root.gold
                        light: root.bone
                        anchors.left: parent.left
                        anchors.leftMargin: root.u * 4
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    TextInput {
                        id: pw
                        anchors.left: lockIcon.right
                        anchors.leftMargin: root.u * 4
                        anchors.right: parent.right
                        anchors.rightMargin: root.u * 4
                        anchors.verticalCenter: parent.verticalCenter
                        color: root.bone
                        selectionColor: root.blood
                        selectedTextColor: root.bone
                        font.family: Theme.fontBody
                        font.pixelSize: root.bodyPx(18)
                        echoMode: TextInput.Password
                        passwordCharacter: "•"
                        readOnly: root.lockScope.busy
                        focus: root.primary
                        clip: true
                        renderType: Text.NativeRendering
                        property int before: 0
                        onTextEdited: {
                            root.lockScope.typed(text.length, text.length > before);
                            before = text.length;
                        }
                        onAccepted: root.lockScope.submit(text)
                        Keys.onPressed: function (event) {
                            if (event.key === Qt.Key_Escape) {
                                if (root.preview)
                                    Shell.lockPreview = false;
                                else
                                    root.clearField();
                                event.accepted = true;
                            }
                        }
                    }
                    Text {
                        visible: pw.text.length === 0
                        anchors.left: pw.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: I18n.t("пароль", "password")
                        color: root.ash
                        font.family: Theme.fontBody
                        font.pixelSize: root.bodyPx(18)
                        renderType: Text.NativeRendering
                    }
                }

                // the button
                Rectangle {
                    id: go
                    width: parent.width
                    height: root.u * 20
                    color: gm.containsMouse && !root.lockScope.busy ? root.bloodHot : root.blood
                    border.width: root.u
                    border.color: root.edge
                    opacity: root.lockScope.busy ? 0.6 : 1
                    Text {
                        anchors.centerIn: parent
                        text: root.lockScope.busy ? I18n.t("проверяю…", "checking…") : I18n.t("Войти", "Sign in")
                        color: root.bone
                        font.family: Theme.fontTitle
                        font.pixelSize: root.titlePx(18)
                        font.bold: true
                        renderType: Text.NativeRendering
                    }
                    MouseArea {
                        id: gm
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !root.lockScope.busy
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.lockScope.submit(pw.text)
                    }
                }

                // the word after a mistake, while checking or on success
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    visible: text !== ""
                    text: root.feedback
                    color: root.feedbackError ? root.bloodHot : root.lockScope.unlocking ? root.gold : root.ash
                    font.family: Theme.fontBody
                    font.pixelSize: root.bodyPx(13)
                    renderType: Text.NativeRendering
                }

                // layout and Caps Lock
                Text {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    visible: text !== ""
                    text: [Niri.layoutShort || "", root.lockScope.caps ? "CAPS LOCK" : ""].filter(s => s !== "").join("   ·   ")
                    color: root.ash
                    font.family: Theme.fontBody
                    font.pixelSize: root.bodyPx(13)
                    renderType: Text.NativeRendering
                }
            }
        }
    }

    // ---- the other screens: the clock and the date alone ----
    Column {
        id: otherMain
        visible: !root.primary
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.portrait ? Math.round(root.height * 0.32) : Math.round((root.height - height) / 2)
        spacing: root.u * 6
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "HH:mm")
            color: root.bone
            style: Text.Outline
            styleColor: root.coal
            font.family: Theme.fontTitle
            font.pixelSize: root.titlePx(126)
            renderType: Text.NativeRendering
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.dateText()
            color: root.gold
            style: Text.Outline
            styleColor: root.coal
            font.family: Theme.fontTitle
            font.pixelSize: root.titlePx(root.portrait ? 18 : 24)
            renderType: Text.NativeRendering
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

    Timer {
        id: breakTimer
        interval: 2200
    }

    // ---- what happens ----
    SequentialAnimation {
        id: shakeAnim
        running: false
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
    NumberAnimation {
        id: errorAnim
        target: root
        property: "errorFlash"
        from: 1
        to: 0
        duration: 520
        easing.type: Easing.OutCubic
    }
    NumberAnimation {
        id: successAnim
        target: root
        property: "successGlow"
        from: 0
        to: 1
        duration: Motion.ms(260)
        easing.type: Easing.OutCubic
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
            breakTimer.restart();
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
            root.successGlow = 1;
            successAnim.restart();
            root.lockScope.hold = Math.max(root.lockScope.hold, 550);
        }
        function onUnlockingChanged() {
            if (!root.lockScope.unlocking) {
                root.successGlow = 0;
                root.errorFlash = 0;
            }
        }
    }

    Timer {
        interval: 300
        running: root.primary
        onTriggered: if (root.primary)
            pw.forceActiveFocus()
    }
    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: {
            root.lockScope.hurry();
            if (root.primary)
                pw.forceActiveFocus();
        }
    }
    Component.onCompleted: if (primary)
        pw.forceActiveFocus()
}
