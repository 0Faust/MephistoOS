// MephistoOS stage 1 shell.
// The shell never talks to Umbriel directly: all compositor state and actions
// go through adapter/mephisto_adapter.py over MEPHISTO_ADAPTER_SOCKET.

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    // ---------------------------------------------------------------- themes
    readonly property var themes: ({
        classic: {
            name: "CLASSIC",
            desk: "#e6dabf",
            face: "#fbf5e6",
            faceAlt: "#efe5cc",
            sunken: "#fffdf6",
            text: "#17141f",
            dim: "#5d5666",
            accent: "#fb407f",
            accentText: "#fffdf6",
            accent2: "#7b4fc9",
            border: "#17141f",
            grid: "#cdbc98",
            font: "Pixeloid Sans",
            mono: "Pixeloid Mono",
            brandFont: "Pixeloid Sans",
            brandSize: 13,
            radius: 2,
            panelHeight: 38
        },
        relic: {
            name: "RELIC",
            desk: "#12080b",
            face: "#221116",
            faceAlt: "#32171e",
            sunken: "#15090c",
            text: "#f4e6cf",
            dim: "#b39788",
            accent: "#a61d2b",
            accentText: "#f4e6cf",
            accent2: "#e5b34b",
            border: "#79502f",
            grid: "#3a1d22",
            font: "DejaVu Serif",
            mono: "DejaVu Sans Mono",
            brandFont: "Jacquard 12 Hell",
            brandSize: 21,
            radius: 1,
            panelHeight: 42
        }
    })

    FontLoader {
        id: jacquard
        source: "fonts/Jacquard12Hell-Regular.ttf"
    }

    // ----------------------------------------------------------- adapter link
    property var state: ({})
    property string linkError: ""
    readonly property string themeName: state.theme === "relic" ? "relic" : "classic"
    readonly property var t: themes[themeName]
    readonly property bool linked: ctl.connected && state.connected === true

    function ingest(line) {
        try {
            const message = JSON.parse(line);
            if (message && message.type === "state") {
                root.state = message;
                root.linkError = "";
            } else if (message && message.type === "error") {
                root.linkError = String(message.error || "adapter error");
            }
        } catch (error) {
            console.log("mephisto: bad adapter line:", line);
        }
    }

    function send(message) {
        if (!ctl.connected)
            return;
        ctl.write(JSON.stringify(message) + "\n");
        ctl.flush();
    }

    function act(action, extra) {
        const message = Object.assign({ type: "action", action: action }, extra || {});
        send(message);
    }

    function workspaceList() {
        const source = Array.isArray(state.workspaces) ? state.workspaces : [];
        // Show the compositor's real inventory.  The nested session config
        // asks Umbriel for four positions on WL-1, so the strip is populated
        // even while it is empty.
        if (source.length === 0) {
            return [{ index: 1, name: "1", window_count: 0, focused: false, active: true }];
        }
        return source.slice().sort((a, b) => (a.index || 0) - (b.index || 0));
    }

    function focusedWindow() {
        const windows = Array.isArray(state.windows) ? state.windows : [];
        for (let i = 0; i < windows.length; i++) {
            if (windows[i] && windows[i].focused)
                return windows[i];
        }
        return null;
    }

    function panelTitle() {
        const window = focusedWindow();
        if (!window)
            return "MephistoOS  ·  Umbriel";
        const title = String(window.title || "").trim();
        const app = String(window.app_id || "").trim();
        if (title && app)
            return title + "   ·   " + app;
        return title || app || "MephistoOS";
    }

    function workspaceTarget(workspace) {
        if (workspace.name !== undefined && workspace.name !== null && String(workspace.name) !== "")
            return String(workspace.name);
        return workspace.index;
    }

    property var now: new Date()

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    Socket {
        id: ctl
        path: Quickshell.env("MEPHISTO_ADAPTER_SOCKET")
              || ((Quickshell.env("XDG_RUNTIME_DIR") || "") + "/mephistoos-adapter/control.sock")
        connected: true
        parser: SplitParser {
            onRead: (line) => root.ingest(line)
        }
        onConnectionStateChanged: {
            if (connected) {
                root.linkError = "";
                ctl.write('{"type":"get-state"}\n');
                ctl.flush();
            } else {
                retry.restart();
            }
        }
        onError: (error) => {
            root.linkError = String(error);
            retry.restart();
        }
    }

    Timer {
        id: retry
        interval: 750
        repeat: true
        running: false
        onTriggered: {
            if (!ctl.connected)
                ctl.connected = true;
        }
    }

    // -------------------------------------------------------------- wallpaper
    PanelWindow {
        anchors {
            top: true
            left: true
            right: true
            bottom: true
        }
        color: root.t.desk
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "mephistoos-background"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        focusable: false

        Canvas {
            id: wallpaper
            anchors.fill: parent
            property var palette: root.t
            onPaletteChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            onPaint: {
                const ctx = getContext("2d");
                const p = palette;
                ctx.reset();
                ctx.fillStyle = p.desk;
                ctx.fillRect(0, 0, width, height);

                if (root.themeName === "classic") {
                    ctx.globalAlpha = 0.28;
                    ctx.strokeStyle = p.grid;
                    ctx.lineWidth = 1;
                    for (let x = 0.5; x < width; x += 32) {
                        ctx.beginPath();
                        ctx.moveTo(x, 0);
                        ctx.lineTo(x, height);
                        ctx.stroke();
                    }
                    for (let y = 0.5; y < height; y += 32) {
                        ctx.beginPath();
                        ctx.moveTo(0, y);
                        ctx.lineTo(width, y);
                        ctx.stroke();
                    }
                    ctx.globalAlpha = 0.16;
                    ctx.fillStyle = p.accent2;
                    for (let y = 16; y < height; y += 96) {
                        for (let x = 16; x < width; x += 128) {
                            ctx.fillRect(x, y, 2, 2);
                        }
                    }
                } else {
                    const glow = ctx.createRadialGradient(width * 0.22, -height * 0.1, 20,
                                                           width * 0.22, -height * 0.1, height * 0.9);
                    glow.addColorStop(0, "rgba(166,29,43,0.52)");
                    glow.addColorStop(0.45, "rgba(90,20,30,0.20)");
                    glow.addColorStop(1, "rgba(18,8,11,0)");
                    ctx.fillStyle = glow;
                    ctx.fillRect(0, 0, width, height);

                    ctx.globalAlpha = 0.12;
                    ctx.strokeStyle = p.accent2;
                    ctx.lineWidth = 1;
                    const step = 56;
                    for (let x = -height; x < width + height; x += step) {
                        ctx.beginPath();
                        ctx.moveTo(x, 0);
                        ctx.lineTo(x + height, height);
                        ctx.stroke();
                        ctx.beginPath();
                        ctx.moveTo(x + height, 0);
                        ctx.lineTo(x, height);
                        ctx.stroke();
                    }
                    ctx.globalAlpha = 0.22;
                    for (let y = 28; y < height; y += 112) {
                        for (let x = 28; x < width; x += 112) {
                            ctx.beginPath();
                            ctx.arc(x + ((y / 112) % 2) * 28, y, 2.2, 0, Math.PI * 2);
                            ctx.fillStyle = p.accent2;
                            ctx.fill();
                        }
                    }
                }
                ctx.globalAlpha = 1;
            }
        }
    }

    // ------------------------------------------------------------------ panel
    PanelWindow {
        id: panel
        anchors {
            bottom: true
            left: true
            right: true
        }
        implicitHeight: root.t.panelHeight
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "mephistoos-bar"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        exclusiveZone: root.t.panelHeight
        focusable: false

        Rectangle {
            anchors.fill: parent
            color: root.t.face

            Image {
                visible: root.themeName === "relic"
                anchors.fill: parent
                source: "assets/sanctum_damask_64x64.png"
                fillMode: Image.Tile
                opacity: 0.16
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: root.themeName === "relic" ? 1 : 2
                color: root.t.accent2
            }

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                height: 1
                color: root.t.border
                opacity: 0.55
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 10

            // Start / brand block.
            Rectangle {
                Layout.preferredWidth: brandRow.implicitWidth + 14
                Layout.preferredHeight: root.t.panelHeight - 10
                Layout.alignment: Qt.AlignVCenter
                color: root.t.accent
                radius: root.t.radius

                Row {
                    id: brandRow
                    anchors.centerIn: parent
                    spacing: 7

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "M"
                        color: root.t.accentText
                        font.family: root.t.brandFont
                        font.pixelSize: root.themeName === "relic" ? 24 : 16
                        font.bold: root.themeName !== "relic"
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: -2
                        Text {
                            text: "MEPHISTO"
                            color: root.t.accentText
                            font.family: root.t.brandFont
                            font.pixelSize: root.themeName === "relic" ? 17 : 11
                            font.bold: root.themeName !== "relic"
                            font.letterSpacing: root.themeName === "relic" ? 1.2 : 1.6
                        }
                        Text {
                            text: "OS · UMBRIEL"
                            color: root.t.accentText
                            opacity: 0.78
                            font.family: root.t.mono
                            font.pixelSize: 7
                            font.letterSpacing: 0.8
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.act("spawn", { command: "foot" })
                }
            }

            // Workspaces.
            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: 4

                Repeater {
                    model: root.workspaceList()

                    delegate: Rectangle {
                        id: workspaceCell
                        required property var modelData
                        width: 25
                        height: root.t.panelHeight - 12
                        radius: root.t.radius
                        color: modelData.focused
                               ? root.t.accent
                               : (modelData.window_count > 0 ? root.t.faceAlt : "transparent")
                        border.width: modelData.active && !modelData.focused ? 1 : 0
                        border.color: root.t.accent2

                        Text {
                            anchors.centerIn: parent
                            text: workspaceCell.modelData.index
                            color: workspaceCell.modelData.focused ? root.t.accentText : root.t.text
                            font.family: root.t.mono
                            font.pixelSize: 11
                            font.bold: workspaceCell.modelData.focused
                        }

                        Rectangle {
                            visible: workspaceCell.modelData.window_count > 0
                            anchors.bottom: parent.bottom
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottomMargin: 2
                            width: Math.min(12, 2 + workspaceCell.modelData.window_count * 2)
                            height: 2
                            color: workspaceCell.modelData.focused ? root.t.accentText : root.t.accent2
                            opacity: 0.85
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.act("workspace-switch", {
                                workspace: root.workspaceTarget(workspaceCell.modelData)
                            })
                        }
                    }
                }
            }

            // Active window title.
            Item {
                Layout.fillWidth: true
                Layout.minimumWidth: 80
                Layout.preferredHeight: parent.height

                Text {
                    anchors.centerIn: parent
                    width: parent.width - 12
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: "▸  " + root.panelTitle()
                    color: root.t.text
                    font.family: root.t.mono
                    font.pixelSize: root.themeName === "relic" ? 12 : 11
                    opacity: root.focusedWindow() ? 1.0 : 0.65
                }
            }

            // Clock.
            Column {
                Layout.alignment: Qt.AlignVCenter
                spacing: -1
                Text {
                    anchors.right: parent.right
                    text: Qt.formatDateTime(root.now, "HH:mm")
                    color: root.t.text
                    font.family: root.t.mono
                    font.pixelSize: 14
                    font.bold: true
                }
                Text {
                    anchors.right: parent.right
                    text: Qt.formatDateTime(root.now, "dd.MM.yyyy")
                    color: root.t.dim
                    font.family: root.t.mono
                    font.pixelSize: 8
                }
            }

            // Theme switch.
            Rectangle {
                Layout.alignment: Qt.AlignVCenter
                Layout.preferredWidth: themeLabel.implicitWidth + 14
                Layout.preferredHeight: root.t.panelHeight - 14
                color: "transparent"
                border.width: 1
                border.color: root.t.accent2
                radius: root.t.radius

                Text {
                    id: themeLabel
                    anchors.centerIn: parent
                    text: root.t.name
                    color: root.t.accent2
                    font.family: root.t.mono
                    font.pixelSize: 9
                    font.letterSpacing: 1.0
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.send({ type: "theme-toggle" })
                }
            }

            // Adapter link indicator.
            Row {
                Layout.alignment: Qt.AlignVCenter
                spacing: 5

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7
                    height: 7
                    radius: 4
                    color: root.linked ? "#2fbf71" : (root.state.connected ? "#e0a52b" : "#c0392b")
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "IPC"
                    color: root.t.dim
                    font.family: root.t.mono
                    font.pixelSize: 8
                    font.letterSpacing: 1.0
                }
            }
        }
    }
}
