import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services

// Seamless Diegetic Interactive Theme Scenes for Mephisto (Obsidian Forge),
// Relic (Gothic Cathedral Observatory), and Serp (Liquid Glass Alpine Penthouse).
// Every interactive element (Clock/Weather, Main Display, Telemetry Console) renders
// DIRECTLY inside the physical glass screens of each 1920x1080 artwork — ZERO floating boxes.
// Shares the exact hotspot contract with ClassicRoomWall (mainCrtRect, pvmCrtRect, monitorOn,
// handleMainClick, handlePvmClick) so Background.qml routes clicks identically across all 4 themes.
Item {
    id: root

    required property string screenName
    readonly property string themeKind: Theme.mephisto ? "mephisto" : Theme.relic ? "relic" : "serp"
    readonly property bool paused: Motion.still || Power.eco || Shell.stillScreen(screenName)
    readonly property bool monitorOn: true
    readonly property bool blindsOn: Config.wallpaper.classicRoomBlinds || Timers.focusActive

    readonly property url sceneUrl: themeKind === "mephisto"
        ? Qt.resolvedUrl("../assets/mephisto/mephisto_scene.png")
        : themeKind === "relic"
        ? Qt.resolvedUrl("../assets/relic/relic_scene.png")
        : Qt.resolvedUrl("../assets/serp/serp_scene.png")

    // Exact PreserveAspectCrop mapping from 1920x1080 art coordinates to viewport pixels
    readonly property real imgScale: Math.max(width / 1920.0, height / 1080.0)
    readonly property real imgW: 1920.0 * imgScale
    readonly property real imgH: 1080.0 * imgScale
    readonly property real imgOffX: (width - imgW) * 0.5
    readonly property real imgOffY: (height - imgH) * 0.5

    // Per-theme measured physical screen rects in normalized [0..1] 1920x1080 art coordinates
    readonly property var geo: {
        if (themeKind === "mephisto") {
            return ({
                "clock": { "x": 0.264, "y": 0.746, "w": 0.080, "h": 0.070, "rot": -2.0, "skew": 0.0 },
                "main":  { "x": 0.376, "y": 0.448, "w": 0.248, "h": 0.252, "rot": 0.0, "skew": 0.0 },
                "tele":  { "x": 0.664, "y": 0.528, "w": 0.150, "h": 0.190, "rot": 2.4, "skew": -0.04 },
                "accent": "#ff6a2b",
                "ink": "#ffd8c4",
                "dim": "#b87a62"
            });
        }
        if (themeKind === "relic") {
            return ({
                "clock": { "x": 0.256, "y": 0.654, "w": 0.058, "h": 0.136, "rot": 0.0, "skew": 0.0 },
                "main":  { "x": 0.456, "y": 0.604, "w": 0.088, "h": 0.176, "rot": 0.0, "skew": 0.0 },
                "tele":  { "x": 0.664, "y": 0.656, "w": 0.106, "h": 0.118, "rot": 2.2, "skew": -0.25 },
                "accent": "#f0c975",
                "ink": "#f5e6c8",
                "dim": "#b89c6a"
            });
        }
        // serp (Liquid Glass Alpine Penthouse)
        return ({
            "clock": { "x": 0.080, "y": 0.680, "w": 0.076, "h": 0.132, "rot": 0.0, "skew": 0.0 },
            "main":  { "x": 0.376, "y": 0.464, "w": 0.248, "h": 0.256, "rot": 0.0, "skew": 0.0 },
            "tele":  { "x": 0.654, "y": 0.698, "w": 0.078, "h": 0.100, "rot": 5.5, "skew": -0.24 },
            "accent": "#8fd3ff",
            "ink": "#eef6ff",
            "dim": "#9cb8d4"
        });
    }

    property real time: 0
    property real flash: 0
    property string clockTime: Qt.formatTime(new Date(), "hh:mm")
    property string dateStr: Qt.formatDate(new Date(), "d MMM")

    property int pvmMode: 0              // 0 = SYS.MON, 1 = NET.MON, 2 = AUD.MON
    property string mainOverride: ""     // "" = auto, "term", "media", "timer"
    property int cpuPct: 0
    property int gpuPct: 0
    property string ramStr: "—"
    property string ssdStr: "—"
    property real _cpuPrevTotal: 0
    property real _cpuPrevIdle: 0

    readonly property bool hasMedia: !!(Lyrics.playing && Lyrics.title)
    readonly property bool hasTimer: Timers.items && Timers.items.length > 0
    readonly property string mainMode: mainOverride !== "" ? mainOverride : (hasTimer ? "timer" : hasMedia ? "media" : "term")

    readonly property string todPhase: {
        const mode = Config.wallpaper.classicRoomTime || "auto";
        if (mode === "dawn" || mode === "day" || mode === "sunset" || mode === "night")
            return mode;
        const h = new Date().getHours();
        if (h >= 5 && h < 9)
            return "dawn";
        if (h >= 9 && h < 17)
            return "day";
        if (h >= 17 && h < 21)
            return "sunset";
        return "night";
    }

    readonly property string wxKind: {
        const ov = Config.wallpaper.classicRoomWeather || "auto";
        if (ov && ov !== "auto")
            return ov;
        const c = Forecast.now ? Forecast.now.code : 0;
        if (c >= 95)
            return "storm";
        if ((c >= 71 && c <= 77) || c === 85 || c === 86)
            return "snow";
        if ((c >= 51 && c <= 67) || (c >= 80 && c <= 82))
            return "rain";
        if (c === 45 || c === 48)
            return "fog";
        if (c >= 2 && c <= 3)
            return "clouds";
        return "clear";
    }

    readonly property string wxTemp: Forecast.now ? (Forecast.now.temp > 0 ? "+" : "") + Math.round(Forecast.now.temp) + "°" : ""
    readonly property bool statsActive: visible && !paused
    property double timerNow: Date.now()
    readonly property string timerText: {
        const it = (Timers.items || [])[0];
        return !it ? "00:00" : Timers.clock(it.kind === "stopwatch" ? Timers.elapsed(it, timerNow) : Timers.left(it, timerNow));
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.statsActive && root.mainMode === "timer"
        triggeredOnStart: true
        onTriggered: root.timerNow = Date.now()
    }

    // Hotspot rectangles exposed directly to Background.qml (mephistoos-desktop)
    readonly property rect mainCrtRect: Qt.rect(mainDisplay.x, mainDisplay.y, mainDisplay.width, mainDisplay.height)
    readonly property rect pvmCrtRect: Qt.rect(teleDisplay.x, teleDisplay.y, teleDisplay.width, teleDisplay.height)

    readonly property var particles: {
        const pts = [];
        for (let i = 1; i <= 56; i++) {
            const hx = Math.sin(i * 127.1 + 311.7) * 43758.5453;
            const hy = Math.sin(i * 269.5 + 183.3) * 43758.5453;
            pts.push({
                "x": hx - Math.floor(hx),
                "y": hy - Math.floor(hy),
                "s": 0.45 + ((i * 29) % 100) / 100,
                "p": ((i * 53) % 628) / 100
            });
        }
        return pts;
    }
    property real _stormCooldown: 6.0

    // 24 FPS atmospheric overlay timer (auto-paused in fullscreen/games/eco)
    Timer {
        running: root.visible && !root.paused
        interval: 42
        repeat: true
        onTriggered: {
            root.time += 0.042;
            if (root.wxKind === "storm") {
                root._stormCooldown -= 0.042;
                if (root._stormCooldown <= 0) {
                    root.flash = 0.85;
                    root._stormCooldown = 4.5 + Math.random() * 6.5;
                }
            }
            if (root.flash > 0.01)
                root.flash = Math.max(0, root.flash - 0.08);
            atmoCanvas.requestPaint();
        }
    }

    Timer {
        running: root.visible
        interval: 10000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            const now = new Date();
            root.clockTime = Qt.formatTime(now, "hh:mm");
            root.dateStr = Qt.formatDate(now, "d MMM");
        }
    }

    Timer {
        running: root.statsActive
        interval: 4000
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            cpuFile.reload();
            memFile.reload();
        }
    }

    Timer {
        running: root.statsActive
        interval: 60000
        repeat: true
        triggeredOnStart: true
        onTriggered: diskProc.running = true
    }

    FileView {
        id: cpuFile
        path: "/proc/stat"
        onLoaded: {
            const f = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + f[4];
            const total = f.reduce((a, b) => a + b, 0);
            if (root._cpuPrevTotal > 0 && total > root._cpuPrevTotal)
                root.cpuPct = Math.round(Math.max(0, Math.min(100, (1 - (idle - root._cpuPrevIdle) / (total - root._cpuPrevTotal)) * 100)));
            root._cpuPrevTotal = total;
            root._cpuPrevIdle = idle;
        }
    }

    FileView {
        id: memFile
        path: "/proc/meminfo"
        onLoaded: {
            const t = text();
            const g = k => parseInt((t.match(new RegExp(k + ":\\s+(\\d+)")) || [0, 0])[1]);
            const total = g("MemTotal");
            const avail = g("MemAvailable");
            const usedKb = Math.max(0, total - avail);
            if (total > 0)
                root.ramStr = (usedKb / 1048576).toFixed(1) + "G";
        }
    }

    Process {
        id: diskProc
        command: ["df", "-B1", "--output=used,pcent", "/"]
        stdout: SplitParser {
            onRead: line => {
                const m = line.trim().match(/^(\d+)\s+(\d+)%/);
                if (m)
                    root.ssdStr = Math.round(Number(m[1]) / 1073741824) + "G";
            }
        }
    }

    Process {
        id: statsWatch
        running: root.statsActive
        command: ["python3", Quickshell.shellDir + "/scripts/sysmon-watch.py", "--interval", "5"]
        stdout: SplitParser {
            onRead: line => {
                const raw = String(line || "").trim();
                if (!raw.startsWith("{"))
                    return;
                const msg = JSON.parse(raw);
                if (msg.t === "gpu" && Array.isArray(msg.v) && msg.v.length >= 1)
                    root.gpuPct = Math.round(Math.max(0, Math.min(100, Number(msg.v[0]) || 0)));
            }
        }
    }

    Component.onCompleted: atmoCanvas.requestPaint()

    onThemeKindChanged: atmoCanvas.requestPaint()

    function handleMainClick() {
        const order = ["term", "media", "timer"];
        const idx = order.indexOf(mainMode);
        mainOverride = order[(idx + 1) % order.length];
    }

    function handlePvmClick() {
        pvmMode = (pvmMode + 1) % 3;
    }

    // ---- Layer 1: Native 1920x1080 Custom Diegetic Artwork ----
    Image {
        id: sceneBg
        anchors.fill: parent
        source: root.sceneUrl
        sourceSize: Qt.size(1920, 1080)
        fillMode: Image.PreserveAspectCrop
        smooth: root.themeKind === "serp"
        asynchronous: true
        cache: true
    }

    // Subtle time-of-day lighting grade & Focus Mode dim
    Rectangle {
        anchors.fill: parent
        color: root.blindsOn ? Qt.rgba(0, 0, 0, 0.34)
            : root.todPhase === "dawn" ? Qt.rgba(0.95, 0.55, 0.30, 0.06)
            : root.todPhase === "sunset" ? Qt.rgba(0.90, 0.35, 0.18, 0.08)
            : root.todPhase === "night" ? Qt.rgba(0.02, 0.03, 0.08, 0.10)
            : Qt.rgba(0, 0, 0, 0)
    }

    // ---- Layer 2: Live Atmospheric Effects (Embers / Candle Dust / Rain / Snow / Fog / Storm) ----
    Canvas {
        id: atmoCanvas
        anchors.fill: parent
        onPaint: {
            const ctx = getContext("2d");
            const w = width, h = height;
            if (w <= 0 || h <= 0)
                return;
            ctx.clearRect(0, 0, w, h);

            const t = root.time;
            const kind = root.themeKind;
            const wx = root.wxKind;
            const pts = root.particles;

            if (kind === "mephisto") {
                for (let i = 0; i < 42; i++) {
                    const p = pts[i];
                    const py = ((p.y - t * 0.05 * p.s) % 1 + 1) % 1;
                    const px = (p.x + Math.sin(t * 1.4 + p.p) * 0.015 + 1) % 1;
                    const a = Math.max(0, (1 - py) * 0.65);
                    ctx.fillStyle = i % 3 === 0 ? "rgba(255, 175, 72, " + a.toFixed(2) + ")" : "rgba(255, 76, 28, " + a.toFixed(2) + ")";
                    const sz = 1.5 + p.s * 1.8;
                    ctx.fillRect(px * w, py * h * 0.78, sz, sz);
                }
            } else if (kind === "relic") {
                for (let i = 0; i < 36; i++) {
                    const p = pts[i];
                    const px = (p.x + Math.sin(t * 0.35 + p.p) * 0.016 + 1) % 1;
                    const py = ((p.y - t * 0.012 * p.s) % 1 + 1) % 1;
                    const a = 0.16 + 0.34 * (0.5 + 0.5 * Math.sin(t * 1.5 + p.p));
                    ctx.fillStyle = "rgba(248, 214, 132, " + a.toFixed(2) + ")";
                    ctx.beginPath();
                    ctx.arc(px * w, py * h * 0.80, 1.1 + p.s * 1.1, 0, Math.PI * 2);
                    ctx.fill();
                }
            }

            if (wx === "rain" || wx === "storm") {
                ctx.strokeStyle = kind === "mephisto" ? "rgba(255, 195, 175, 0.25)" : "rgba(195, 222, 255, 0.32)";
                ctx.lineWidth = 1.1;
                ctx.beginPath();
                for (let i = 0; i < pts.length; i++) {
                    const p = pts[i];
                    const py = ((p.y + t * 0.92 * p.s) % 1) * h * 0.72;
                    const px = ((p.x + t * 0.12) % 1) * w;
                    ctx.moveTo(px, py);
                    ctx.lineTo(px - 6, py + 18 + p.s * 12);
                }
                ctx.stroke();
            } else if (wx === "snow") {
                ctx.fillStyle = "rgba(240, 248, 255, 0.62)";
                for (let i = 0; i < pts.length; i++) {
                    const p = pts[i];
                    const py = ((p.y + t * 0.10 * p.s) % 1) * h * 0.72;
                    const px = ((p.x + Math.sin(t * 1.0 + p.p) * 0.022 + 1) % 1) * w;
                    ctx.beginPath();
                    ctx.arc(px, py, 1.3 + p.s * 1.8, 0, Math.PI * 2);
                    ctx.fill();
                }
            } else if (wx === "fog") {
                const fog = ctx.createLinearGradient(0, h * 0.25, 0, h * 0.72);
                fog.addColorStop(0, "rgba(210, 220, 232, 0.0)");
                fog.addColorStop(0.55, "rgba(210, 220, 232, 0.18)");
                fog.addColorStop(1, "rgba(210, 220, 232, 0.04)");
                ctx.fillStyle = fog;
                ctx.fillRect(0, h * 0.25, w, h * 0.47);
            }

            if (root.flash > 0.01) {
                ctx.fillStyle = "rgba(235, 242, 255, " + (root.flash * 0.30).toFixed(2) + ")";
                ctx.fillRect(0, 0, w, h * 0.72);
            }
        }
    }

    // ---- Layer 3: Diegetic Display 1 — Physical Desk Clock Glass (ZERO background box) ----
    Item {
        id: clockDisplay
        x: Math.round(root.imgOffX + root.geo.clock.x * root.imgW)
        y: Math.round(root.imgOffY + root.geo.clock.y * root.imgH)
        width: Math.round(root.geo.clock.w * root.imgW)
        height: Math.round(root.geo.clock.h * root.imgH)
        rotation: root.geo.clock.rot

        Column {
            anchors.centerIn: parent
            spacing: 2
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.clockTime
                color: root.geo.accent
                font {
                    family: Theme.fontMono
                    pixelSize: Math.max(13, Math.min(Math.round(clockDisplay.width * 0.23), Math.round(clockDisplay.height * 0.36)))
                    bold: true
                }
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.wxTemp !== "" ? root.wxTemp : root.dateStr
                font.family: Theme.fontMono
                font.pixelSize: Math.max(9, Math.min(Math.round(clockDisplay.width * 0.14), Math.round(clockDisplay.height * 0.20)))
                color: root.geo.ink
                opacity: 0.85
            }
        }
    }

    // ---- Layer 4: Diegetic Display 2 — Physical Main Monitor Glass (ZERO background box) ----
    Item {
        id: mainDisplay
        x: Math.round(root.imgOffX + root.geo.main.x * root.imgW)
        y: Math.round(root.imgOffY + root.geo.main.y * root.imgH)
        width: Math.round(root.geo.main.w * root.imgW)
        height: Math.round(root.geo.main.h * root.imgH)
        rotation: root.geo.main.rot

        readonly property bool narrow: width < 240
        readonly property int pad: Math.max(10, Math.round(Math.min(width, height) * 0.08))

        Column {
            anchors.fill: parent
            anchors.margins: mainDisplay.pad
            spacing: mainDisplay.narrow ? 6 : 8

            Text {
                width: parent.width
                elide: Text.ElideRight
                color: root.geo.accent
                text: root.mainMode === "media" ? "NOW PLAYING" : root.mainMode === "timer" ? "FOCUS TIMER" : (root.themeKind === "mephisto" ? "SANCTUM // TERM" : root.themeKind === "relic" ? "CODEX // LOG" : "STUDIO // OS")
                font {
                    family: Theme.fontMono
                    pixelSize: mainDisplay.narrow ? 10 : 12
                    bold: true
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: root.geo.accent
                opacity: 0.35
            }

            // Mode 1: Terminal / Live OS Status
            Column {
                visible: root.mainMode === "term"
                width: parent.width
                spacing: mainDisplay.narrow ? 4 : 6
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: Theme.fontMono
                    font.pixelSize: mainDisplay.narrow ? 10 : 13
                    color: root.geo.ink
                    text: mainDisplay.narrow ? "WM: Umbriel" : "$ mephisto status --" + root.themeKind
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: Theme.fontMono
                    font.pixelSize: mainDisplay.narrow ? 10 : 12
                    color: root.geo.ink
                    opacity: 0.85
                    text: mainDisplay.narrow ? ("WIN: " + (Niri.windows ? Niri.windows.length : 0) + " · WS: " + (Niri.workspaces ? Niri.workspaces.length : 1)) : ("  WM: Umbriel  ·  Windows: " + (Niri.windows ? Niri.windows.length : 0) + "  ·  WS: " + (Niri.workspaces ? Niri.workspaces.length : 1))
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: Theme.fontMono
                    font.pixelSize: mainDisplay.narrow ? 10 : 12
                    color: root.geo.ink
                    opacity: 0.85
                    text: mainDisplay.narrow ? (root.wxKind.toUpperCase() + " " + root.wxTemp) : ("  Sky: " + root.todPhase.toUpperCase() + "  ·  Weather: " + root.wxKind.toUpperCase() + (root.wxTemp ? " " + root.wxTemp : ""))
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: Theme.fontMono
                    font.pixelSize: mainDisplay.narrow ? 10 : 12
                    color: root.geo.accent
                    text: mainDisplay.narrow ? ("PWR: " + (Power.discharging ? Power.percent + "%" : "AC")) : ("  VPN: " + (Wifi.vpnActive ? Wifi.activeVpn.name : "off") + "  ·  Power: " + (Power.discharging ? Power.percent + "% BAT" : "AC"))
                }
                Text {
                    visible: !mainDisplay.narrow
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                    color: root.geo.dim
                    text: "  [click screen to switch mode]"
                }
            }

            // Mode 2: Live Media Player
            Column {
                visible: root.mainMode === "media"
                width: parent.width
                spacing: 6
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    color: root.geo.ink
                    text: Lyrics.title || I18n.t("Тишина", "Idle")
                    font {
                        family: Theme.fontBody
                        pixelSize: mainDisplay.narrow ? 11 : 15
                        bold: true
                    }
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    color: root.geo.dim
                    text: Lyrics.artist || I18n.t("Запусти трек", "Play media")
                    font {
                        family: Theme.fontBody
                        pixelSize: mainDisplay.narrow ? 10 : 12
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 4
                    radius: 2
                    color: Qt.rgba(1, 1, 1, 0.14)
                    Rectangle {
                        height: parent.height
                        radius: 2
                        width: Lyrics.player && Lyrics.player.length > 0 ? Math.min(parent.width, parent.width * (Lyrics.player.position / Lyrics.player.length)) : 0
                        color: root.geo.accent
                    }
                }
            }

            // Mode 3: Focus Timer
            Column {
                visible: root.mainMode === "timer"
                width: parent.width
                spacing: 6
                Text {
                    width: parent.width
                    color: root.geo.accent
                    text: root.timerText
                    font {
                        family: Theme.fontMono
                        pixelSize: mainDisplay.narrow ? 20 : 30
                        bold: true
                    }
                }
                Text {
                    width: parent.width
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    font.family: Theme.fontBody
                    font.pixelSize: mainDisplay.narrow ? 10 : 12
                    color: root.geo.dim
                    text: Timers.items && Timers.items.length > 0 ? (Timers.items[0].label || I18n.t("Таймер", "Timer")) : I18n.t("Введи «15м» в лаунчере", "Type “15m” in launcher")
                }
            }
        }
    }

    // ---- Layer 5: Diegetic Display 3 — Physical Right Telemetry Monitor Glass (perspective-sheared) ----
    Item {
        id: teleDisplay
        x: Math.round(root.imgOffX + root.geo.tele.x * root.imgW)
        y: Math.round(root.imgOffY + root.geo.tele.y * root.imgH)
        width: Math.round(root.geo.tele.w * root.imgW)
        height: Math.round(root.geo.tele.h * root.imgH)
        rotation: root.geo.tele.rot
        transform: Matrix4x4 {
            matrix: Qt.matrix4x4(
                1, root.geo.tele.skew, 0, -root.geo.tele.skew * teleDisplay.height * 0.5,
                0, 1,                  0, 0,
                0, 0,                  1, 0,
                0, 0,                  0, 1
            )
        }

        readonly property bool compact: width < 185
        readonly property int pad: compact ? 8 : 14

        Column {
            anchors.fill: parent
            anchors.margins: teleDisplay.pad
            spacing: teleDisplay.compact ? 4 : 7

            Text {
                width: parent.width
                color: root.geo.accent
                text: root.pvmMode === 0 ? "SYS.MON 1/3" : root.pvmMode === 1 ? "NET.MON 2/3" : "AUD.MON 3/3"
                font {
                    family: Theme.fontMono
                    pixelSize: teleDisplay.compact ? 10 : 12
                    bold: true
                }
            }

            Rectangle {
                width: parent.width
                height: 1
                color: root.geo.accent
                opacity: 0.35
            }

            // Mode 0: SYS.MON
            Column {
                visible: root.pvmMode === 0
                width: parent.width
                spacing: teleDisplay.compact ? 3 : 5
                Text { font.family: Theme.fontMono; font.pixelSize: teleDisplay.compact ? 10 : 12; color: root.geo.ink; text: "CPU  " + root.cpuPct + "%" }
                Text { font.family: Theme.fontMono; font.pixelSize: teleDisplay.compact ? 10 : 12; color: root.geo.ink; text: "GPU  " + root.gpuPct + "%" }
                Text { font.family: Theme.fontMono; font.pixelSize: teleDisplay.compact ? 10 : 12; color: root.geo.ink; text: "RAM  " + root.ramStr }
                Text { font.family: Theme.fontMono; font.pixelSize: teleDisplay.compact ? 10 : 12; color: root.geo.ink; text: "SSD  " + root.ssdStr }
            }

            // Mode 1: NET.MON
            Column {
                visible: root.pvmMode === 1
                width: parent.width
                spacing: teleDisplay.compact ? 3 : 5
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: Theme.fontMono
                    font.pixelSize: teleDisplay.compact ? 10 : 12
                    color: root.geo.ink
                    text: "NET " + (Wifi.connected ? Wifi.connected.name : Wifi.wiredDevice ? "ETH" : "OFF")
                }
                Text {
                    font.family: Theme.fontMono
                    font.pixelSize: teleDisplay.compact ? 10 : 12
                    color: root.geo.ink
                    text: "SIG " + (Wifi.connected ? Math.round(Wifi.strength * 100) + "%" : "—")
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: Theme.fontMono
                    font.pixelSize: teleDisplay.compact ? 10 : 12
                    color: Wifi.vpnActive ? root.geo.accent : root.geo.dim
                    text: "VPN " + (Wifi.vpnActive ? Wifi.activeVpn.name : "OFF")
                }
            }

            // Mode 2: AUD.MON
            Column {
                visible: root.pvmMode === 2
                width: parent.width
                spacing: teleDisplay.compact ? 3 : 5
                Text {
                    font.family: Theme.fontMono
                    font.pixelSize: teleDisplay.compact ? 10 : 12
                    color: root.geo.ink
                    text: "VOL " + (Audio.muted ? "MUTE" : Math.round(Audio.volume * 100) + "%")
                }
                Text {
                    width: parent.width
                    elide: Text.ElideRight
                    font.family: Theme.fontMono
                    font.pixelSize: teleDisplay.compact ? 10 : 12
                    color: root.geo.dim
                    text: Audio.nodeName(Audio.sink)
                }
                Text {
                    font.family: Theme.fontMono
                    font.pixelSize: teleDisplay.compact ? 10 : 12
                    color: Audio.micMuted ? Theme.danger : root.geo.ink
                    text: "MIC " + (Audio.micMuted ? "MUTE" : "LIVE")
                }
            }
        }
    }
}
