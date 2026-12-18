pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import qs.widgets

// Sanctuary: a gate over a sea of clouds, with a pixel familiar that reacts to typing and
// password state. The sky follows the hour and shell theme; the side board shows system status.
// A key or a click wakes it ("press any key"); the login plate rises over the gate (the
// key already counts). A wrong password clouds the sky with lightning; the right one
// opens the gate (the unlock style "gate" carries the light on over the desktop).
Item {
    id: root

    required property string screenName
    required property bool primary
    required property var lockScope
    required property date now
    property bool preview: false

    readonly property bool reactions: Config.lock.reactions
    readonly property real boxScale: Math.max(1, Math.round(Theme.u * (Config.lock.size || 1)) / Theme.u)
    readonly property point fxOrigin: Qt.point(0.5, (gate.y + gate.height * 0.55) / Math.max(1, height))
    property bool awake: false
    readonly property string user: Quickshell.env("USER") || "user"
    property string uid: ""
    // the side panels need room: a landscape screen
    readonly property bool roomy: width >= 1500 && width > height

    // ---- light or dark, from the shell's theme ----
    readonly property bool dark: Theme.night
    readonly property color ink: dark ? "#e8ecff" : "#2f3d6e"
    readonly property color dim: dark ? "#a9b3e0" : "#6a7aa8"
    readonly property color outline: dark ? "#0a0d22" : "#2f3d6e"
    readonly property color gold: "#e8b84a"
    readonly property real hour: now.getHours() + now.getMinutes() / 60
    readonly property var palette: {
        const h = hour;
        if (dark) {
            if (h >= 5 && h < 9)
                return {
                    "top": "#1b2457",
                    "bottom": "#7a5a8a",
                    "cloud": "#8b86c4",
                    "shade": "#3f3f86",
                    "sun": "#f4f1d0",
                    "night": 1
                };
            if (h >= 9 && h < 17)
                return {
                    "top": "#162660",
                    "bottom": "#3f5c9e",
                    "cloud": "#8fa0d8",
                    "shade": "#3a4a8a",
                    "sun": "#f4f1d0",
                    "night": 1
                };
            if (h >= 17 && h < 22)
                return {
                    "top": "#141a4a",
                    "bottom": "#5a3f8f",
                    "cloud": "#8a7cc4",
                    "shade": "#3c3580",
                    "sun": "#f4f1d0",
                    "night": 1
                };
            return {
                "top": "#070b26",
                "bottom": "#28306e",
                "cloud": "#6f74b8",
                "shade": "#2c2f6e",
                "sun": "#f4f1d0",
                "night": 1
            };
        }
        if (h >= 5 && h < 9)
            return {
                "top": "#6a7fd6",
                "bottom": "#ffc7a6",
                "cloud": "#fff1e6",
                "shade": "#e2a6bd",
                "sun": "#fff0b0",
                "night": 0
            };
        if (h >= 9 && h < 17)
            return {
                "top": "#3d8ef0",
                "bottom": "#c4ecff",
                "cloud": "#ffffff",
                "shade": "#b7d3f3",
                "sun": "#fff6c0",
                "night": 0
            };
        if (h >= 17 && h < 21)
            return {
                "top": "#4b4fa6",
                "bottom": "#ffb28c",
                "cloud": "#ffe2d2",
                "shade": "#c48aa9",
                "sun": "#ffd28a",
                "night": 0.1
            };
        // a light theme at night: a pastel twilight, never black
        return {
            "top": "#7b74c9",
            "bottom": "#f6c3d8",
            "cloud": "#fff0f6",
            "shade": "#c9a3cf",
            "sun": "#fff3c4",
            "night": 0.3
        };
    }
    readonly property point sunPos: {
        if (palette.night > 0.5)
            return Qt.point(0.8, 0.15);
        const k = Math.max(0, Math.min(1, (hour - 5) / 16));
        return Qt.point(0.12 + k * 0.76, 0.12 + 0.14 * (1 - Math.sin(Math.PI * k)));
    }

    Process {
        running: true
        command: ["id", "-u"]
        stdout: StdioCollector {
            onStreamFinished: root.uid = String(text).trim()
        }
    }

    // ---- sky ----
    property real time: 0
    property real storm: 0
    property real glow: 0
    Timer {
        // stepped like the art: 12 moves a second
        interval: 83
        repeat: true
        running: !Motion.still && root.visible
        onTriggered: root.time += 0.083
    }
    ShaderEffect {
        anchors.fill: parent
        property real time: root.time
        property real cell: Theme.u * 3
        property real night: root.palette.night
        property real storm: root.storm
        property real glow: root.glow
        property size resolution: Qt.size(width, height)
        property point sunPos: root.sunPos
        property point gatePos: root.fxOrigin
        property color skyTop: root.palette.top
        property color skyBottom: root.palette.bottom
        property color cloud: root.palette.cloud
        property color cloudShade: root.palette.shade
        property color sun: root.palette.sun
        fragmentShader: Qt.resolvedUrl("../../shaders/heaven_sky.frag.qsb")
    }

    // sparkles drifting down
    Repeater {
        model: Config.lock.hearts ? 18 : 0
        PxIcon {
            required property int index
            name: index % 3 ? "sparkle" : "sparkleStar"
            pixel: Math.max(1, Theme.u * (index % 4 === 0 ? 2 : 1))
            ink: "#ffffff"
            fill: index % 2 ? "#fff6c8" : "#ffffff"
            property real baseX: (index * 0.137 + 0.05) % 1
            property real phase: index * 0.61
            x: Math.round((baseX * root.width + Math.sin(root.time * 0.5 + phase) * Theme.u * 10) / Theme.u) * Theme.u
            y: Math.round(((root.time * (14 + index % 5 * 5) * Theme.u + phase * root.height) % (root.height + 40)) - 20)
            opacity: (Math.floor(root.time * 3 + index) % 4 === 0 ? 0.35 : 0.85) * (root.dark ? 0.75 : 1)
        }
    }

    // ---- the gate, and the angel by it ----
    HeavenGate {
        id: gate
        cell: Math.max(Theme.u * 2, Math.floor(Math.min(root.height * 0.52 / rows, root.width * 0.5 / cols)))
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(root.height * 0.29)
        heart: Theme.accent
    }
    // what she says
    Item {
        visible: angel.visible && angel.say !== ""
        x: Math.round(angel.x + angel.width * 0.5 - width / 2)
        y: Math.round(angel.y - height - Theme.u * 2)
        width: bubbleText.implicitWidth + Theme.u * 14
        height: bubbleText.implicitHeight + Theme.u * 10
        HeavenPlate {
            anchors.fill: parent
            pill: true
            dark: root.dark
        }
        PxText {
            id: bubbleText
            anchors.centerIn: parent
            text: angel.say
            color: root.ink
        }
    }

    // ---- corners: the logo, the indicators, who and where ----
    Column {
        x: Theme.u * 12
        y: Theme.u * 10
        spacing: Theme.u * 3
        AngelLogo {
            visible: Config.lock.logo
            pixel: Theme.u * 2
            fontSize: Theme.sizeHuge
        }
        PxText {
            text: I18n.t("СВЯТИЛИЩЕ MEPHISTOOS", "MEPHISTOOS SANCTUARY")
            kind: "title"
            color: root.gold
            style: Text.Outline
            styleColor: root.outline
            font.bold: true
        }
    }
    LockIndicators {
        id: indicators
        visible: Config.lock.indicators
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: Theme.u * 10
        lockScope: root.lockScope
        now: root.now
        heaven: true
        dark: root.dark
    }
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(Theme.u * 8, gate.y - height - Theme.u * 10)
        spacing: Theme.u * 2
        PxText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(root.now, "HH") + (root.now.getSeconds() % 2 || !root.reactions ? ":" : " ") + Qt.formatTime(root.now, "mm")
            font.family: Theme.fontTitle
            font.pixelSize: Theme.fontPx(72, Theme.fontTitle)
            color: "#ffffff"
            style: Text.Outline
            styleColor: root.outline
        }
        PxText {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.locale(Config.appearance.language === "en" ? "en_US" : "ru_RU").toString(root.now, "dddd, d MMMM")
            kind: "title"
            color: "#ffffff"
            style: Text.Outline
            styleColor: root.outline
        }
    }
    PxText {
        visible: root.primary
        x: Theme.u * 12
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.u * 8
        text: "UID " + (root.uid || "—") + " · " + root.user
        color: "#ffffff"
        style: Text.Outline
        styleColor: root.outline
    }
    PxText {
        visible: root.primary
        anchors.right: parent.right
        anchors.rightMargin: Theme.u * 12
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.u * 8
        text: "MephistoOS · " + I18n.t("Святилище", "Sanctuary")
        color: "#ffffff"
        style: Text.Outline
        styleColor: root.outline
    }

    // ---- right: the notice board ----
    property int missedNow: Notifs.history.filter(h => h.time > root.lockScope.lockedAt).length
    property string uptime: ""
    Timer {
        interval: 60000
        repeat: true
        running: root.primary
        triggeredOnStart: true
        onTriggered: root.uptime = Story.uptimeText()
    }
    readonly property var notices: {
        const out = [];
        out.push(Updates.available ? {
            "icon": "download",
            "title": I18n.t("Обновление MephistoOS", "MephistoOS update"),
            "text": I18n.t("доступно: %1 изм. — Настройки → Обновления", "available: %1 changes — Settings → Updates").arg(Updates.behind)
        } : {
            "icon": "check",
            "title": I18n.t("MephistoOS обновлён", "MephistoOS is up to date"),
            "text": I18n.t("последняя версия", "the latest version")
        });
        const apps = LockStream.notified.filter((a, i, all) => all.indexOf(a) === i);
        out.push({
            "icon": "bell",
            "title": I18n.t("Пока тебя не было", "While you were away"),
            "text": root.missedNow > 0 ? I18n.t("уведомлений: %1", "notifications: %1").arg(root.missedNow) + (apps.length ? " · " + apps.slice(0, 3).join(", ") : "") : I18n.t("тишина ♡", "all quiet ♡")
        });
        if (Lyrics.title)
            out.push({
                "icon": "music",
                "title": I18n.t("Сейчас играет", "Now playing"),
                "text": Lyrics.title + (Lyrics.artist ? " — " + Lyrics.artist : "")
            });
        out.push({
            "icon": "monitor",
            "title": I18n.t("Сегодня за компьютером", "At the computer today"),
            "text": root.uptime
        });
        out.push({
            "icon": "sparkle",
            "title": I18n.t("Святилище MephistoOS", "MephistoOS Sanctuary"),
            "text": I18n.t("система готова к работе", "system ready")
        });
        return out;
    }
    Item {
        id: board
        visible: Config.lock.notices && root.primary && root.roomy
        anchors.right: parent.right
        anchors.rightMargin: Theme.u * 12
        y: indicators.y + indicators.height + Theme.u * 10
        width: Theme.u * 190
        height: boardCol.implicitHeight + Theme.u * 22
        HeavenPlate {
            anchors.fill: parent
            dark: root.dark
            corner: 3
        }
        Column {
            id: boardCol
            x: Theme.u * 10
            y: Theme.u * 10
            width: parent.width - Theme.u * 20
            spacing: Theme.u * 5
            PxText {
                text: I18n.t("✦ ОБЪЯВЛЕНИЯ ✦", "✦ NOTICES ✦")
                kind: "title"
                color: root.dark ? root.gold : "#b5832f"
                font.bold: true
            }
            Repeater {
                model: root.notices
                Row {
                    id: notice
                    required property var modelData
                    width: boardCol.width
                    spacing: Theme.u * 4
                    PxIcon {
                        name: notice.modelData.icon
                        ink: root.ink
                        fill: root.gold
                    }
                    Column {
                        width: notice.width - Theme.u * 14
                        spacing: Theme.u
                        PxText {
                            width: parent.width
                            text: notice.modelData.title
                            color: root.ink
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        PxText {
                            width: parent.width
                            text: notice.modelData.text
                            kind: "tiny"
                            color: root.dim
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }

    // ---- "press any key": a slanted ribbon ----
    Item {
        id: ribbon
        visible: root.primary && !root.awake && !root.lockScope.unlocking
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(Math.min(root.height - height - Theme.u * 24, gate.y + gate.height + Theme.u * 10))
        width: ribbonText.implicitWidth + Theme.u * 60
        height: ribbonText.implicitHeight + Theme.u * 10
        opacity: Math.floor(root.time * 1.6) % 3 === 2 ? 0.55 : 1
        Rectangle {
            anchors.fill: parent
            color: root.dark ? Qt.rgba(0.09, 0.11, 0.24, 0.92) : Qt.rgba(1, 1, 1, 0.92)
            border.width: Theme.u
            border.color: root.dark ? root.gold : root.ink
            transform: Matrix4x4 {
                matrix: Qt.matrix4x4(1, -0.3, 0, ribbon.height * 0.15, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1)
            }
            Repeater {
                model: 8
                Rectangle {
                    required property int index
                    x: index < 4 ? Theme.u * (3 + index * 6) : parent.width - Theme.u * (6 + (index - 4) * 6)
                    y: Theme.u
                    width: Theme.u * 3
                    height: parent.height - Theme.u * 2
                    color: root.gold
                }
            }
        }
        PxText {
            id: ribbonText
            anchors.centerIn: parent
            text: I18n.t("НАЖМИТЕ ЛЮБУЮ КЛАВИШУ ✦", "PRESS ANY KEY ✦")
            kind: "title"
            color: root.ink
            font.bold: true
        }
    }

    // ---- the login plate ----
    Item {
        id: cardHolder
        // stays visible while hidden: the field inside keeps the keys
        visible: root.primary
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(gate.y + gate.height * 0.42 - height / 2) + (root.awake ? 0 : Theme.u * 24)
        width: card.width * root.boxScale
        height: card.height * root.boxScale
        opacity: root.awake && !root.lockScope.unlocking ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Motion.ms(220)
            }
        }
        Behavior on y {
            NumberAnimation {
                duration: Motion.ms(260)
                easing.type: Easing.OutBack
            }
        }
        property real shakeX: 0
        transform: Translate {
            x: cardHolder.shakeX
        }
        Keys.onEscapePressed: if (root.preview)
            Shell.lockPreview = false

        Item {
            id: card
            transformOrigin: Item.TopLeft
            scale: root.boxScale
            layer.enabled: root.boxScale !== 1
            layer.smooth: false
            width: Theme.u * 190
            height: cardCol.implicitHeight + Theme.u * 24

            HeavenPlate {
                anchors.fill: parent
                corner: 3
                dark: root.dark
                rim: root.dark ? "#d9a94a" : "#e8b84a"
                edge: root.dark ? "#5a3c12" : "#9a6a24"
            }
            Repeater {
                model: 4
                Rectangle {
                    required property int index
                    width: Theme.u * 4
                    height: width
                    rotation: 45
                    color: root.gold
                    border.width: Math.max(1, Theme.u / 2)
                    border.color: "#9a6a24"
                    x: index % 2 ? card.width - Theme.u * 10 : Theme.u * 6
                    y: index < 2 ? Theme.u * 6 : card.height - Theme.u * 10
                }
            }
            Column {
                id: cardCol
                x: Theme.u * 14
                y: Theme.u * 12
                width: card.width - Theme.u * 28
                spacing: Theme.u * 6

                PxText {
                    anchors.horizontalCenter: parent.horizontalCenter
        text: I18n.t("ВОЙТИ В СВЯТИЛИЩЕ", "ENTER THE SANCTUARY")
                    kind: "title"
                    color: root.dark ? root.gold : "#b5832f"
                    font.bold: true
                }
                Row {
                    spacing: Theme.u * 6
                    Item {
                        width: Theme.u * 34
                        height: Theme.u * 28
                        HeavenPlate {
                            anchors.fill: parent
                            pill: true
                            corner: 4
                            shadow: false
                            dark: root.dark
                            fill: root.dark ? "#1b2452" : "#eaf4ff"
                        }
                        AngelLogo {
                            anchors.centerIn: parent
                            emblemOnly: true
                            pixel: Theme.u
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.u
                        PxText {
                            text: root.user
                            kind: "title"
                            color: root.ink
                            font.bold: true
                        }
                        PxText {
                            text: I18n.t("сеанс MephistoOS", "MephistoOS session")
                            color: root.dim
                        }
                    }
                }
                HeartPassword {
                    id: field
                    width: parent.width
                    heaven: true
                    dark: root.dark
                    busy: root.lockScope.busy
                    reactions: root.reactions
                    placeholder: I18n.t("пароль", "password")
                    onAccepted: root.lockScope.submit(text)
                    onHurried: root.lockScope.hurry()
                    onTyped: (length, added) => {
                        root.awake = true;
                        doze.restart();
                        root.lockScope.typed(length, added);
                    }
                    onBroke: (x, y) => {
                        const p = field.mapToItem(root, x, y);
                        burst.drop(p.x, p.y);
                    }
                    Component.onCompleted: focusField()
                }
                Item {
                    width: parent.width
                    height: Theme.u * 20
                    HeavenPlate {
                        anchors.fill: parent
                        pill: true
                        corner: 3
                        dark: root.dark
                        fill: enter.containsMouse ? "#ffe39a" : root.dark ? "#d9a94a" : "#fff0c4"
                        rim: root.gold
                    }
                    PxText {
                        anchors.centerIn: parent
                        text: root.lockScope.busy ? I18n.t("ОТКРЫВАЮ ВРАТА…", "OPENING THE GATE…") : I18n.t("ВОЙТИ", "ENTER")
                        kind: "title"
                        color: "#2f3d6e"
                        font.bold: true
                    }
                    MouseArea {
                        id: enter
                        anchors.fill: parent
                        enabled: root.awake
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.lockScope.submit(field.text);
                            field.focusField();
                        }
                    }
                }
                Row {
                    spacing: Theme.u * 4
                    visible: Config.lock.indicators && (root.lockScope.caps || Niri.layoutShort !== "")
                    Rectangle {
                        visible: root.lockScope.caps
                        width: capsText.implicitWidth + Theme.u * 8
                        height: Theme.u * 11
                        color: "#e86a7a"
                        PxText {
                            id: capsText
                            anchors.centerIn: parent
                            text: "CAPS LOCK"
                            kind: "tiny"
                            color: "#ffffff"
                            font.bold: true
                        }
                    }
                    PxText {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Niri.layoutShort !== ""
                        text: I18n.t("раскладка: ", "layout: ") + Niri.layoutShort
                        kind: "tiny"
                        color: root.dim
                    }
                }
                PxText {
                    width: parent.width
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                    visible: text !== ""
                    text: root.lockScope.status || (root.preview ? I18n.t("предпросмотр: пароль не проверяется, Esc — выход", "preview: the password is not checked, Esc to exit") : "")
                    color: root.lockScope.fails > 0 ? "#e86a7a" : root.dim
                }
            }
        }
    }

    // a wrong password: a flash of lightning
    Rectangle {
        id: lightning
        anchors.fill: parent
        color: "#ffffff"
        opacity: 0
    }
    HeartBurst {
        id: burst
        anchors.fill: parent
        poolSize: 72
        shapes: ["sparkle", "sparkleStar", "heartSmall"]
        colors: ["#ffffff", "#fff2b8", "#e8b84a", "#a9cdf2"]
        gravity: 0.2
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: {
            root.lockScope.hurry();
            root.awake = true;
            doze.restart();
            angel.poke();
            field.focusField();
        }
    }
    // nothing typed for a while: back to "press any key"
    Timer {
        id: doze
        interval: 25000
        onTriggered: if (field.text === "" && !root.lockScope.busy)
            root.awake = false
    }

    SequentialAnimation {
        id: shakeAnim
        loops: 3
        NumberAnimation {
            target: cardHolder
            property: "shakeX"
            to: Theme.u * 6
            duration: Motion.ms(40)
        }
        NumberAnimation {
            target: cardHolder
            property: "shakeX"
            to: -Theme.u * 6
            duration: Motion.ms(40)
        }
        NumberAnimation {
            target: cardHolder
            property: "shakeX"
            to: 0
            duration: Motion.ms(40)
        }
    }
    SequentialAnimation {
        id: stormAnim
        NumberAnimation {
            target: root
            property: "storm"
            to: 1
            duration: Motion.ms(120)
        }
        PauseAnimation {
            duration: Motion.ms(500)
        }
        NumberAnimation {
            target: root
            property: "storm"
            to: 0
            duration: Motion.ms(700)
        }
    }
    SequentialAnimation {
        id: flashAnim
        PropertyAction {
            target: lightning
            property: "opacity"
            value: 0.65
        }
        PauseAnimation {
            duration: 50
        }
        PropertyAction {
            target: lightning
            property: "opacity"
            value: 0
        }
        PauseAnimation {
            duration: 70
        }
        PropertyAction {
            target: lightning
            property: "opacity"
            value: 0.4
        }
        PauseAnimation {
            duration: 40
        }
        PropertyAction {
            target: lightning
            property: "opacity"
            value: 0
        }
    }
    ParallelAnimation {
        id: openAnim
        NumberAnimation {
            target: gate
            property: "open"
            from: 0
            to: 1
            duration: Motion.ms(600)
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: root
            property: "glow"
            from: 0
            to: 1
            duration: Motion.ms(700)
            easing.type: Easing.InQuad
        }
    }

    Timer {
        id: demoKeys
        interval: 85
        repeat: true
        property string pending: ""
        onTriggered: {
            if (pending === "") {
                stop();
                root.lockScope.submit(field.text);
                return;
            }
            field.text += pending[0];
            pending = pending.slice(1);
        }
    }
    Connections {
        target: root.lockScope
        function onRelayKey(text, key) {
            if (root.primary)
                field.feed(text, key);
        }
        function onDemo(text) {
            if (!root.primary)
                return;
            root.awake = true;
            field.clear();
            demoKeys.pending = text;
            demoKeys.restart();
        }
        function onShake() {
            shakeAnim.restart();
            if (!root.reactions || !root.primary) {
                field.clear();
                return;
            }
            field.fail();
            stormAnim.restart();
            flashAnim.restart();
        }
        function onSuccess() {
            if (!root.reactions)
                return;
            field.win();
            openAnim.restart();
            const p = Qt.point(root.fxOrigin.x * root.width, root.fxOrigin.y * root.height);
            burst.burst(p.x, p.y, root.primary ? 40 : 16, Theme.u * 9);
        }
        function onTyped(length, added) {
            if (!root.reactions || !root.primary || !added)
                return;
            const p = field.mapToItem(root, field.caretX, 0);
            burst.pop(p.x, p.y);
        }
    }
}
