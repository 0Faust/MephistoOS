import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services

// MephistoOS Classic — Adaptive Hi-Bit Pixel Room Wallpaper (0% CPU GPU shader).
// Reacts live to real sun elevation (or manual time), Forecast weather (rain/snow/fog/storm),
// and Focus Mode (pixel venetian blinds roll down when Timers.focusActive).
Item {
    id: root

    required property string screenName
    readonly property bool paused: Motion.still || Shell.stillScreen(screenName)

    property real time: 0
    property real flash: 0
    property real sunElev: computeSunElev(new Date())
    property string clockTime: Qt.formatTime(new Date(), "hh:mm")

    // Manual override or real solar elevation in degrees
    function computeSunElev(now) {
        const mode = Config.wallpaper.classicRoomTime || "auto";
        if (mode === "dawn")
            return 6;
        if (mode === "day")
            return 45;
        if (mode === "sunset")
            return -1;
        if (mode === "night")
            return -30;

        // Real solar elevation using Forecast.place (or timezone longitude fallback)
        const lat = (Forecast.place && isFinite(Forecast.place.lat)) ? Forecast.place.lat : 48.0;
        const lon = (Forecast.place && isFinite(Forecast.place.lon)) ? Forecast.place.lon : (-now.getTimezoneOffset() / 4.0);
        const start = new Date(now.getFullYear(), 0, 0);
        const doy = Math.floor((now - start) / 86400000);
        const rad = Math.PI / 180;
        const decl = 23.44 * Math.sin((2 * Math.PI / 365) * (doy - 81)) * rad;
        const utcHours = now.getUTCHours() + now.getUTCMinutes() / 60.0;
        const solarTime = utcHours + lon / 15.0;
        const ha = (solarTime - 12.0) * 15.0 * rad;
        const sinEl = Math.sin(lat * rad) * Math.sin(decl) + Math.cos(lat * rad) * Math.cos(decl) * Math.cos(ha);
        return Math.asin(Math.max(-1, Math.min(1, sinEl))) / rad;
    }

    // 7 solar keyframes smoothly blending the 4 real artist-drawn textures (nightTex <-> baseTex <-> dayTex)
    readonly property var keys: [
        { "e": -90, "day": 0.0,  "night": 1.0,  "stars": 1.0  },
        { "e": -14, "day": 0.0,  "night": 1.0,  "stars": 1.0  },
        { "e": -7,  "day": 0.0,  "night": 0.65, "stars": 0.45 },
        { "e": -1,  "day": 0.0,  "night": 0.0,  "stars": 0.0  },
        { "e": 6,   "day": 0.55, "night": 0.0,  "stars": 0.0  },
        { "e": 22,  "day": 1.0,  "night": 0.0,  "stars": 0.0  },
        { "e": 90,  "day": 1.0,  "night": 0.0,  "stars": 0.0  }
    ]

    readonly property var mood: {
        const ks = keys;
        const e = sunElev;
        let i = 0;
        while (i < ks.length - 2 && e > ks[i + 1].e)
            i++;
        const a = ks[i], b = ks[i + 1];
        const t = Math.max(0, Math.min(1, (e - a.e) / Math.max(0.001, b.e - a.e)));
        return {
            "day": a.day + (b.day - a.day) * t,
            "night": a.night + (b.night - a.night) * t,
            "stars": a.stars + (b.stars - a.stars) * t
        };
    }

    // Live weather from Forecast (or manual override in Settings / QuickPanel)
    readonly property string wxKind: {
        const ov = Config.wallpaper.classicRoomWeather || "auto";
        if (ov !== "auto")
            return ov;
        return Forecast.now ? Forecast.kind(Forecast.now.code) : "clear";
    }
    readonly property real wRain: wxKind === "storm" ? 1.0 : wxKind === "rain" ? 0.78 : 0.0
    readonly property real wSnow: wxKind === "snow" ? 0.85 : 0.0
    readonly property real wCloud: (wxKind === "storm" || wxKind === "rain" || wxKind === "snow") ? 0.80 : wxKind === "cloudy" ? 0.58 : wxKind === "fog" ? 0.50 : wxKind === "partly" ? 0.25 : 0.0
    readonly property real wFog: wxKind === "fog" ? 0.85 : wxKind === "storm" ? 0.35 : wxKind === "rain" ? 0.22 : 0.0

    // Focus Mode / manual closing pixel curtains
    property real curtainsLevel: (Timers.focusActive || Config.wallpaper.classicRoomBlinds) ? 1.0 : 0.0
    Behavior on curtainsLevel {
        NumberAnimation {
            duration: Motion.ms(900)
            easing.type: Easing.InOutCubic
        }
    }

    // Aspect-preserving PreserveAspectCrop UV mapping for 16:9 artwork
    readonly property real screenAspect: width / Math.max(1, height)
    readonly property real artAspect: 16.0 / 9.0
    readonly property vector2d coverScale: screenAspect < artAspect
        ? Qt.vector2d(screenAspect / artAspect, 1.0)
        : Qt.vector2d(1.0, artAspect / screenAspect)
    readonly property vector2d coverOffset: Qt.vector2d((1.0 - coverScale.x) * 0.5, (1.0 - coverScale.y) * 0.5)
    readonly property bool shaderAnimNeeded: root.flash > 0.001 || root.wRain > 0.01 || root.wSnow > 0.01 || root.wFog > 0.01 || root.wCloud > 0.01 || root.mood.stars > 0.01
    readonly property bool starsOnlyAnim: root.shaderAnimNeeded && root.flash <= 0.001 && root.wRain <= 0.01 && root.wSnow <= 0.01 && root.wFog <= 0.01 && root.wCloud <= 0.01
    readonly property bool timed: DeskClock.sceneFps > 0 && DeskClock.sceneFps <= 24 && visible && !paused && shaderAnimNeeded && !starsOnlyAnim
    property bool counted: false
    property int _flashStep: 0
    property int _stormInterval: 4200
    readonly property bool monitorOn: Config.wallpaper.classicRoomMonitor && baseImg.status === Image.Ready
    readonly property bool statsActive: root.visible && !root.paused && monitorOn
    readonly property rect mainCrtRect: Qt.rect(mainCrtCanvas.x, mainCrtCanvas.y, mainCrtCanvas.width, mainCrtCanvas.height)
    readonly property rect pvmCrtRect: Qt.rect(deskTelemetryCanvas.x, deskTelemetryCanvas.y, deskTelemetryCanvas.width, deskTelemetryCanvas.height)
    function handleMainClick() {
        if (!root.monitorOn)
            return;
        if (root.mainMode === "timer" && root.hasTimer) {
            Timers.toggle(Timers.items[0].id);
        } else if (root.mainMode === "media" && Lyrics.player) {
            Lyrics.player.togglePlaying();
        } else {
            root.mainOverride = (root.mainOverride + 1) % 4;
        }
        if (mainCrtCanvas.visible)
            mainCrtCanvas.requestPaint();
    }
    function handlePvmClick() {
        if (!root.monitorOn)
            return;
        root.pvmPage = (root.pvmPage + 1) % 3;
        if (deskTelemetryCanvas.visible)
            deskTelemetryCanvas.requestPaint();
    }
    readonly property real artScaleX: root.width / Math.max(0.001, root.coverScale.x)
    readonly property real artScaleY: root.height / Math.max(0.001, root.coverScale.y)
    readonly property string wxTempText: Forecast.now ? Forecast.deg(Forecast.now.temp).replace("−", "-") : ""
    readonly property var pxGlyphs: ({
        "0": ["0110","1001","1001","1001","0110"],
        "1": ["0100","1100","0100","0100","1110"],
        "2": ["1110","0001","0110","1000","1111"],
        "3": ["1110","0001","0110","0001","1110"],
        "4": ["1001","1001","1111","0001","0001"],
        "5": ["1111","1000","1110","0001","1110"],
        "6": ["0111","1000","1110","1001","0110"],
        "7": ["1111","0001","0010","0100","0100"],
        "8": ["0110","1001","0110","1001","0110"],
        "9": ["0110","1001","0111","0001","1110"],
        ":": ["00","10","00","10","00"],
        ".": ["00","00","00","00","10"],
        "+": ["000","010","111","010","000"],
        "-": ["000","000","111","000","000"],
        "°": ["11","11","00","00","00"],
        "%": ["1001","0010","0100","1001","0000"],
        " ": ["00","00","00","00","00"],
        "C": ["0111","1000","1000","1000","0111"],
        "P": ["1110","1001","1110","1000","1000"],
        "U": ["1001","1001","1001","1001","0110"],
        "G": ["0111","1000","1011","1001","0111"],
        "R": ["1110","1001","1110","1010","1001"],
        "A": ["0110","1001","1111","1001","1001"],
        "M": ["10001","11011","10101","10001","10001"],
        "S": ["0111","1000","0110","0001","1110"],
        "D": ["1110","1001","1001","1001","1110"],
        "Y": ["1001","1001","0110","0010","0010"],
        "O": ["0110","1001","1001","1001","0110"],
        "N": ["1001","1101","1011","1001","1001"],
        "Z": ["1111","0010","0100","1000","1111"],
        "B": ["1110","1001","1110","1001","1110"],
        "E": ["1111","1000","1110","1000","1111"],
        "F": ["1111","1000","1110","1000","1000"],
        "H": ["1001","1001","1111","1001","1001"],
        "I": ["111","010","010","010","111"],
        "J": ["0011","0001","0001","1001","0110"],
        "K": ["1001","1010","1100","1010","1001"],
        "L": ["1000","1000","1000","1000","1111"],
        "Q": ["0110","1001","1001","1011","0111"],
        "T": ["111","010","010","010","010"],
        "V": ["1001","1001","1001","0110","0110"],
        "W": ["10001","10001","10101","11011","10001"],
        "X": ["1001","0110","0110","0110","1001"],
        "/": ["001","001","010","100","100"],
        ">": ["100","010","001","010","100"],
        "_": ["0000","0000","0000","0000","1111"]
    })
    readonly property var wxGlyphs: ({
        "sun":   ["00100","10101","01110","10101","00100"],
        "moon":  ["01110","11000","11000","11000","01110"],
        "cloud": ["00000","01100","11110","11111","00000"],
        "fog":   ["11110","00000","01111","00000","11110"],
        "rain":  ["01110","11111","00000","01010","10100"],
        "snow":  ["10101","01110","11111","01110","10101"],
        "storm": ["01110","11111","00110","01100","00100"]
    })
    property real cpuLoad: 0
    property real ramRatio: 0
    property string ramLabel: "0.0G"
    property real gpuLoad: 0
    property int gpuTemp: -1
    property int ssdPct: 0
    property string ssdLabel: "0G"
    property real _cpuPrevTotal: 0
    property real _cpuPrevIdle: 0
    property int pvmPage: 0          // 0 = SYS.MON, 1 = NET.MON, 2 = AUD.MON
    property int mainOverride: 0     // 0 = AUTO, 1 = TERM, 2 = MEDIA, 3 = TIMER
    property int crtTick: 0
    property bool cursorOn: true
    property real netRxRate: 0
    property real netTxRate: 0
    property string netRxLabel: "0K"
    property string netTxLabel: "0K"
    property real _netPrevRx: 0
    property real _netPrevTx: 0
    property real _netPrevMs: 0
    readonly property bool hasTimer: Timers.items.length > 0
    readonly property bool hasMusic: Lyrics.playing || (!!Lyrics.player && Lyrics.title !== "")
    readonly property string mainMode: mainOverride === 1 ? "term" : mainOverride === 2 ? "media" : mainOverride === 3 ? "timer" : (hasTimer ? "timer" : Lyrics.playing ? "media" : "term")
    readonly property bool crtFastTick: root.monitorOn && root.visible && !root.paused && !Motion.still && ((mainMode === "media" && Lyrics.playing) || (pvmPage === 2 && Lyrics.playing))
    function fmtRate(bytesPerSec) {
        if (bytesPerSec >= 1048576)
            return (bytesPerSec / 1048576).toFixed(1) + "M";
        return Math.round(bytesPerSec / 1024) + "K";
    }
    function sanitizePx(str, maxChars) {
        const up = String(str || "").toUpperCase().replace(/[^A-Z0-9 .:+/\-_°%]/g, " ").replace(/\s+/g, " ").trim();
        return up.length > maxChars ? up.slice(0, maxChars) : up;
    }
    function fmtTimerSec(sec) {
        const s = Math.max(0, Math.ceil(sec));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return (m < 10 ? "0" : "") + m + ":" + (r < 10 ? "0" : "") + r;
    }

    function count(on) {
        if (on === counted)
            return;
        counted = on;
        DeskClock.walls += on ? 1 : -1;
    }
    function pxTextWidth(str) {
        let w = 0;
        for (let i = 0; i < str.length; i++) {
            const g = pxGlyphs[str[i]] || pxGlyphs[" "];
            w += g[0].length + (i < str.length - 1 ? 1 : 0);
        }
        return w;
    }
    function drawPxText(ctx, str, x, y, col, s) {
        ctx.fillStyle = col;
        let cx = Math.floor(x);
        for (let i = 0; i < str.length; i++) {
            const g = pxGlyphs[str[i]] || pxGlyphs[" "];
            for (let r = 0; r < g.length; r++) {
                const row = g[r];
                for (let c = 0; c < row.length; c++) {
                    if (row[c] === "1")
                        ctx.fillRect(cx + c * s, y + r * s, s, s);
                }
            }
            cx += (g[0].length + 1) * s;
        }
    }
    function drawPxSprite(ctx, rows, x, y, col, s) {
        ctx.fillStyle = col;
        for (let r = 0; r < rows.length; r++) {
            const row = rows[r];
            for (let c = 0; c < row.length; c++) {
                if (row[c] === "1")
                    ctx.fillRect(x + c * s, y + r * s, s, s);
            }
        }
    }

    onTimedChanged: count(timed)
    Component.onDestruction: count(false)
    onWxKindChanged: {
        if (clockCanvas.visible)
            clockCanvas.requestPaint();
        if (wxKind === "storm" && root.visible && !root.paused && !Motion.still) {
            root.flash = 1.0;
            root._flashStep = 1;
            doubleFlash.restart();
        }
    }
    onClockTimeChanged: if (clockCanvas.visible) clockCanvas.requestPaint()
    onWxTempTextChanged: if (clockCanvas.visible) clockCanvas.requestPaint()
    onCpuLoadChanged: if (deskTelemetryCanvas.visible) deskTelemetryCanvas.requestPaint()
    onGpuLoadChanged: if (deskTelemetryCanvas.visible) deskTelemetryCanvas.requestPaint()
    onGpuTempChanged: if (deskTelemetryCanvas.visible) deskTelemetryCanvas.requestPaint()
    onRamRatioChanged: if (deskTelemetryCanvas.visible) deskTelemetryCanvas.requestPaint()
    onSsdPctChanged: if (deskTelemetryCanvas.visible) deskTelemetryCanvas.requestPaint()
    onSsdLabelChanged: if (deskTelemetryCanvas.visible) deskTelemetryCanvas.requestPaint()
    onPvmPageChanged: {
        if (pvmPage === 1 && root.statsActive)
            netFile.reload();
        if (deskTelemetryCanvas.visible)
            deskTelemetryCanvas.requestPaint();
    }
    onMainModeChanged: if (mainCrtCanvas.visible) mainCrtCanvas.requestPaint()
    onMainOverrideChanged: if (mainCrtCanvas.visible) mainCrtCanvas.requestPaint()
    onNetRxLabelChanged: if (deskTelemetryCanvas.visible && root.pvmPage === 1) deskTelemetryCanvas.requestPaint()
    onNetTxLabelChanged: if (deskTelemetryCanvas.visible && root.pvmPage === 1) deskTelemetryCanvas.requestPaint()

    // Update solar elevation & windowsill clock every minute
    SystemClock {
        enabled: root.visible
        precision: SystemClock.Minutes
        onDateChanged: {
            root.clockTime = Qt.formatTime(date, "hh:mm");
            if ((Config.wallpaper.classicRoomTime || "auto") === "auto")
                root.sunElev = root.computeSunElev(date);
        }
    }
    Connections {
        target: Config.wallpaper
        function onClassicRoomTimeChanged() {
            root.sunElev = root.computeSunElev(new Date());
        }
    }
    Connections {
        target: Forecast
        function onPlaceChanged() {
            root.sunElev = root.computeSunElev(new Date());
        }
    }

    // Shared DeskClock animation tick (stops automatically in fullscreen apps/games)
    Connections {
        target: DeskClock
        enabled: root.timed
        function onTick(dt) {
            root.time = (root.time + Math.min(dt, 0.1)) % 3600;
            if (root.flash > 0)
                root.flash = Math.max(0, root.flash - dt * 2.2);
        }
    }
    // Adaptive low-CPU animation timer: 0 Hz on clear daytime, 12 FPS for gentle night stars,
    // 24 FPS for crisp pixel-art rain/snow/fog (avoids burning 144Hz VSync on static wallpaper)
    Timer {
        running: !root.timed && root.visible && !root.paused && root.shaderAnimNeeded && !Motion.still
        interval: root.starsOnlyAnim ? 83 : 42
        repeat: true
        onTriggered: {
            const dt = interval / 1000.0;
            root.time = (root.time + dt) % 3600;
            if (root.flash > 0)
                root.flash = Math.max(0, root.flash - dt * 2.2);
        }
    }

    // Distant double-pulse lightning timer during thunderstorms
    Timer {
        running: root.visible && !root.paused && root.wxKind === "storm" && !Motion.still
        repeat: true
        interval: root._stormInterval
        onTriggered: {
            root.flash = 1.0;
            root._flashStep = 1;
            doubleFlash.restart();
            root._stormInterval = 3400 + Math.floor(Math.random() * 4800);
        }
    }
    Timer {
        id: doubleFlash
        interval: 150
        onTriggered: if (root._flashStep === 1) {
            root.flash = 0.72;
            root._flashStep = 0;
        }
    }

    Image {
        id: baseImg
        visible: false
        source: Qt.resolvedUrl("../assets/classic/classic_room_base.png")
        sourceSize: Qt.size(1344, 756)
        smooth: false
        asynchronous: true
    }
    Image {
        id: maskImg
        visible: false
        source: Qt.resolvedUrl("../assets/classic/classic_room_mask.png")
        sourceSize: Qt.size(1344, 756)
        smooth: false
        asynchronous: true
    }
    Image {
        id: dayImg
        visible: false
        source: Qt.resolvedUrl("../assets/classic/classic_room_day.png")
        sourceSize: Qt.size(1344, 756)
        smooth: false
        asynchronous: true
    }
    Image {
        id: nightImg
        visible: false
        source: Qt.resolvedUrl("../assets/classic/classic_room_night.png")
        sourceSize: Qt.size(1344, 756)
        smooth: false
        asynchronous: true
    }
    Image {
        id: closedImg
        visible: false
        source: root.curtainsLevel > 0.001 ? Qt.resolvedUrl("../assets/classic/classic_room_closed.png") : ""
        sourceSize: Qt.size(1344, 756)
        smooth: false
        asynchronous: true
    }
    Image {
        id: snowImg
        visible: false
        source: root.wSnow > 0.001 ? Qt.resolvedUrl("../assets/classic/classic_room_snow.png") : ""
        sourceSize: Qt.size(1344, 756)
        smooth: false
        asynchronous: true
    }
    Image {
        id: rainImg
        visible: false
        source: root.wRain > 0.001 ? Qt.resolvedUrl("../assets/classic/classic_room_rain.png") : ""
        sourceSize: Qt.size(1344, 756)
        smooth: false
        asynchronous: true
    }
    Image {
        id: fogImg
        visible: false
        source: root.wFog > 0.001 ? Qt.resolvedUrl("../assets/classic/classic_room_fog.png") : ""
        sourceSize: Qt.size(1344, 756)
        smooth: false
        asynchronous: true
    }
    Image {
        id: cloudyImg
        visible: false
        source: root.wCloud > 0.001 ? Qt.resolvedUrl("../assets/classic/classic_room_cloudy.png") : ""
        sourceSize: Qt.size(1344, 756)
        smooth: false
        asynchronous: true
    }

    ShaderEffect {
        property Item baseTex: baseImg
        property Item maskTex: maskImg
        property Item dayTex: dayImg
        property Item nightTex: nightImg
        property Item closedTex: closedImg.status === Image.Ready ? closedImg : baseImg
        property Item snowTex: snowImg.status === Image.Ready ? snowImg : baseImg
        property Item rainTex: rainImg.status === Image.Ready ? rainImg : baseImg
        property Item fogTex: fogImg.status === Image.Ready ? fogImg : baseImg
        property Item cloudyTex: cloudyImg.status === Image.Ready ? cloudyImg : baseImg
        property real time: root.time
        property real dayW: root.mood.day
        property real nightW: root.mood.night
        property real starAmt: root.mood.stars
        property real wRain: root.wRain
        property real wSnow: root.wSnow
        property real wCloud: root.wCloud
        property real wFog: root.wFog
        property real flash: root.flash
        property real curtains: root.curtainsLevel
        property real calm: Motion.calm ? 1.0 : 0.0
        property vector2d coverScale: root.coverScale
        property vector2d coverOffset: root.coverOffset
        anchors.fill: parent
        visible: baseImg.status === Image.Ready && maskImg.status === Image.Ready && dayImg.status === Image.Ready && nightImg.status === Image.Ready
        fragmentShader: Qt.resolvedUrl("../shaders/classic_room.frag.qsb")
    }

    Timer {
        interval: 4000
        running: root.statsActive
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            cpuFile.reload();
            memFile.reload();
            if (root.pvmPage === 1)
                netFile.reload();
        }
    }
    // 1 Hz slow tick for blinking terminal cursor & timer countdown (0% CPU)
    Timer {
        interval: 1000
        running: root.monitorOn && root.visible && !root.paused && !Motion.still
        repeat: true
        onTriggered: {
            root.cursorOn = !root.cursorOn;
            if (mainCrtCanvas.visible && (root.mainMode === "term" || root.mainMode === "timer"))
                mainCrtCanvas.requestPaint();
        }
    }
    // 10 FPS gentle tick ONLY while music is actively playing on a spectrum screen
    Timer {
        interval: 100
        running: root.crtFastTick
        repeat: true
        onTriggered: {
            root.crtTick = (root.crtTick + 1) % 1000;
            if (mainCrtCanvas.visible && root.mainMode === "media")
                mainCrtCanvas.requestPaint();
            if (deskTelemetryCanvas.visible && root.pvmPage === 2)
                deskTelemetryCanvas.requestPaint();
        }
    }
    Connections {
        target: Audio
        function onVolumeChanged() {
            if (deskTelemetryCanvas.visible && root.pvmPage === 2)
                deskTelemetryCanvas.requestPaint();
        }
        function onMutedChanged() {
            if (deskTelemetryCanvas.visible && root.pvmPage === 2)
                deskTelemetryCanvas.requestPaint();
        }
        function onMicMutedChanged() {
            if (deskTelemetryCanvas.visible && root.pvmPage === 2)
                deskTelemetryCanvas.requestPaint();
        }
    }
    Connections {
        target: Lyrics
        function onTitleChanged() {
            if (mainCrtCanvas.visible)
                mainCrtCanvas.requestPaint();
        }
        function onPlayingChanged() {
            if (mainCrtCanvas.visible)
                mainCrtCanvas.requestPaint();
            if (deskTelemetryCanvas.visible && root.pvmPage === 2)
                deskTelemetryCanvas.requestPaint();
        }
    }
    FileView {
        id: netFile
        path: "/proc/net/dev"
        onLoaded: {
            const lines = text().split("\n");
            let rx = 0, tx = 0;
            for (let i = 2; i < lines.length; i++) {
                const ln = lines[i].trim();
                if (!ln || ln.startsWith("lo:"))
                    continue;
                const parts = ln.split(/[:\s]+/);
                if (parts.length >= 10) {
                    rx += Number(parts[1]) || 0;
                    tx += Number(parts[9]) || 0;
                }
            }
            const nowMs = Date.now();
            if (root._netPrevMs > 0 && nowMs > root._netPrevMs) {
                const dt = (nowMs - root._netPrevMs) / 1000.0;
                root.netRxRate = Math.max(0, (rx - root._netPrevRx) / dt);
                root.netTxRate = Math.max(0, (tx - root._netPrevTx) / dt);
                root.netRxLabel = root.fmtRate(root.netRxRate);
                root.netTxLabel = root.fmtRate(root.netTxRate);
            }
            root._netPrevRx = rx;
            root._netPrevTx = tx;
            root._netPrevMs = nowMs;
        }
    }
    Timer {
        interval: 60000
        running: root.statsActive
        repeat: true
        triggeredOnStart: true
        onTriggered: diskProc.running = true
    }
    FileView {
        id: cpuFile
        path: "/proc/stat"
        onLoaded: {
            const f = text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            const idle = f[3] + f[4], total = f.reduce((a, b) => a + b, 0);
            if (root._cpuPrevTotal > 0 && total > root._cpuPrevTotal)
                root.cpuLoad = Math.max(0, Math.min(1, 1 - (idle - root._cpuPrevIdle) / (total - root._cpuPrevTotal)));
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
            const total = g("MemTotal"), avail = g("MemAvailable");
            const usedKb = Math.max(0, total - avail);
            root.ramRatio = total > 0 ? Math.max(0, Math.min(1, usedKb / total)) : 0;
            root.ramLabel = (usedKb / 1048576).toFixed(1) + "G";
        }
    }
    Process {
        id: diskProc
        command: ["df", "-B1", "--output=used,pcent", "/"]
        stdout: SplitParser {
            onRead: line => {
                const m = line.trim().match(/^(\d+)\s+(\d+)%/);
                if (m) {
                    const usedGb = Math.round(Number(m[1]) / 1073741824);
                    root.ssdLabel = usedGb + "G";
                    root.ssdPct = Math.max(0, Math.min(100, parseInt(m[2])));
                }
            }
        }
    }
    Process {
        id: gpuWatch
        running: root.statsActive
        command: ["python3", Quickshell.shellDir + "/scripts/sysmon-watch.py", "--interval", "5"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const msg = JSON.parse(line);
                    if (msg.t === "gpu" && Array.isArray(msg.v) && msg.v.length >= 2) {
                        root.gpuLoad = Math.max(0, Math.min(1, (Number(msg.v[0]) || 0) / 100));
                        root.gpuTemp = Math.round(Number(msg.v[1]) || -1);
                    }
                } catch (e) {}
            }
        }
    }

    // 1. Built-in Desk Clock Glass (drawn INSIDE the room's own painted retro clock: 448..567, 572..606)
    Canvas {
        id: clockCanvas
        visible: root.monitorOn
        x: Math.round(((448.0 / 1344.0) - root.coverOffset.x) * root.artScaleX)
        y: Math.round(((572.0 / 756.0) - root.coverOffset.y) * root.artScaleY)
        width: Math.round((119.0 / 1344.0) * root.artScaleX)
        height: Math.round((34.0 / 756.0) * root.artScaleY)
        smooth: false
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const tStr = root.clockTime || "00:00";
            const wxStr = root.wxTempText;
            const hasWx = wxStr !== "";
            const wk = root.wxKind === "clear" ? (root.sunElev < -4 ? "moon" : "sun")
                : (root.wxKind === "partly" ? "cloud" : (root.wxGlyphs[root.wxKind] ? root.wxKind : "cloud"));
            const tw = root.pxTextWidth(tStr);
            const wxW = hasWx ? (5 + 2 + root.pxTextWidth(wxStr)) : 0;
            const totalUnits = tw + (hasWx ? (4 + wxW) : 0);
            const s = Math.max(2, Math.floor(Math.min((width - 10) / Math.max(1, totalUnits), (height - 8) / 5)));
            const x0 = Math.floor((width - totalUnits * s) / 2);
            const y0 = Math.floor((height - 5 * s) / 2);

            // Warm amber LED bloom + crisp chunky bitmap digits
            root.drawPxText(ctx, tStr, x0, y0 + s, "#4a3218", s);
            root.drawPxText(ctx, tStr, x0, y0, "#f2c46c", s);
            if (hasWx) {
                const wxX = x0 + (tw + 4) * s;
                root.drawPxSprite(ctx, root.wxGlyphs[wk], wxX, y0, "#c8b4dc", s);
                root.drawPxText(ctx, wxStr, wxX + 7 * s, y0, "#dfd0ec", s);
            }
        }
    }

    // 1.5. Built-in Main Center CRT Monitor Screen (698..868, 450..576 in 1344x756 art)
    // Recessed curved green-phosphor CRT glass with inner bezel shadow, radial glow, and glass sheen
    Canvas {
        id: mainCrtCanvas
        visible: root.monitorOn
        x: Math.round(((698.0 / 1344.0) - root.coverOffset.x) * root.artScaleX)
        y: Math.round(((450.0 / 756.0) - root.coverOffset.y) * root.artScaleY)
        width: Math.round((170.0 / 1344.0) * root.artScaleX)
        height: Math.round((126.0 / 756.0) * root.artScaleY)
        smooth: false
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            // Clip to curved CRT glass silhouette so it sits naturally behind the painted bezel
            const r = Math.max(6, Math.round(Math.min(width, height) * 0.065));
            ctx.save();
            ctx.beginPath();
            ctx.moveTo(r, 0);
            ctx.lineTo(width - r, 0);
            ctx.quadraticCurveTo(width, 0, width, r);
            ctx.lineTo(width, height - r);
            ctx.quadraticCurveTo(width, height, width - r, height);
            ctx.lineTo(r, height);
            ctx.quadraticCurveTo(0, height, 0, height - r);
            ctx.lineTo(0, r);
            ctx.quadraticCurveTo(0, 0, r, 0);
            ctx.closePath();
            ctx.clip();

            // Natural radial CRT phosphor glass gradient (matches right PVM tube depth & warmth)
            const grad = ctx.createRadialGradient(width * 0.5, height * 0.48, Math.min(width, height) * 0.08, width * 0.5, height * 0.5, Math.max(width, height) * 0.68);
            grad.addColorStop(0.0, "#162923");
            grad.addColorStop(0.68, "#101e1a");
            grad.addColorStop(1.0, "#09110f");
            ctx.fillStyle = grad;
            ctx.fillRect(0, 0, width, height);

            // Subtle curved CRT glass highlight along upper dome (matches right PVM glass reflection)
            const sheen = ctx.createLinearGradient(0, 0, 0, height * 0.34);
            sheen.addColorStop(0.0, "rgba(180, 225, 205, 0.085)");
            sheen.addColorStop(0.55, "rgba(180, 225, 205, 0.025)");
            sheen.addColorStop(1.0, "rgba(180, 225, 205, 0.0)");
            ctx.fillStyle = sheen;
            ctx.fillRect(0, 0, width, height * 0.34);

            const gridW = 84;
            const gridH = 58;
            const s = Math.max(2, Math.floor(Math.min((width - 14) / gridW, (height - 14) / gridH)));
            const ox = Math.floor((width - gridW * s) / 2);
            const oy = Math.floor((height - gridH * s) / 2);

            if (root.mainMode === "term") {
                const wsNum = Niri.activeWorkspaceIndex >= 0 ? (Niri.activeWorkspaceIndex + 1) : 1;
                const winCount = Niri.windows ? Niri.windows.length : 0;
                const foc = Niri.focusedWindow;
                const appRaw = foc && foc.app_id ? String(foc.app_id).split(".").pop() : "DESKTOP";
                const appName = root.sanitizePx(appRaw, 11) || "DESKTOP";
                const netOk = Wifi.online || !!Wifi.connected || !!Wifi.wiredDevice;
                const netTxt = Wifi.connected ? ("WIFI " + Math.round(Wifi.strength * 100) + "%") : (Wifi.wiredDevice ? "ETH OK" : (netOk ? "ONLINE" : "OFFLINE"));
                const volTxt = Audio.muted ? "MUTE" : (Math.round(Math.max(0, Math.min(1.5, Audio.volume)) * 100) + "%");

                // Header bar (softened vintage phosphor palette matching SYS.MON's luminance)
                root.drawPxText(ctx, "MEPH.OS", ox + 2 * s, oy + 2 * s, "#6eb88d", s);
                const wsTxt = "WS " + wsNum + " 1/3";
                root.drawPxText(ctx, wsTxt, ox + (gridW - root.pxTextWidth(wsTxt) - 2) * s, oy + 2 * s, "#528a6b", s);
                ctx.fillStyle = "#1d352c";
                ctx.fillRect(ox + 2 * s, oy + 9 * s, (gridW - 4) * s, s);

                // Clean live terminal readout rows
                root.drawPxText(ctx, "> APP " + appName, ox + 2 * s, oy + 13 * s, "#9cd6b2", s);
                root.drawPxText(ctx, "> WIN " + winCount + " OPEN", ox + 2 * s, oy + 22 * s, "#68ad84", s);
                root.drawPxText(ctx, "> NET " + netTxt, ox + 2 * s, oy + 31 * s, "#68ad84", s);
                root.drawPxText(ctx, "> VOL " + volTxt, ox + 2 * s, oy + 40 * s, "#68ad84", s);

                // Blinking phosphor prompt at bottom
                const py = oy + 50 * s;
                root.drawPxText(ctx, ">", ox + 2 * s, py, "#7ec99b", s);
                if (root.cursorOn) {
                    ctx.fillStyle = "#7ec99b";
                    ctx.fillRect(ox + 7 * s, py, 4 * s, 5 * s);
                }
            } else if (root.mainMode === "timer") {
                const it = Timers.items.length > 0 ? Timers.items[0] : null;
                const isRest = !!it && it.kind === "pomodoro" && it.phase === "rest";
                const isRun = !!it && it.end > 0;
                const leftSec = !it ? 0 : isRun ? Math.max(0, (it.end - Date.now()) / 1000.0) : Math.max(0, (it.left || 0) / 1000.0);
                const totalSec = it && it.total > 0 ? (it.total / 1000.0) : 1500;
                const prog = it ? Math.max(0, Math.min(1, 1.0 - leftSec / Math.max(1, totalSec))) : 0;

                const hdr = !it ? "TIMER" : isRest ? "REST" : "FOCUS";
                const hdrCol = isRest ? "#7ec99b" : "#dfb462";
                root.drawPxText(ctx, hdr, ox + 2 * s, oy + 2 * s, hdrCol, s);
                root.drawPxText(ctx, "3/3", ox + (gridW - root.pxTextWidth("3/3") - 2) * s, oy + 2 * s, "#528a6b", s);
                ctx.fillStyle = "#1d352c";
                ctx.fillRect(ox + 2 * s, oy + 9 * s, (gridW - 4) * s, s);

                // Large 2x pixel countdown
                const bigTxt = it ? root.fmtTimerSec(leftSec) : "25:00";
                const bw = root.pxTextWidth(bigTxt) * 2;
                const bx = ox + Math.floor((gridW - bw) / 2) * s;
                const by = oy + 18 * s;
                root.drawPxText(ctx, bigTxt, bx, by + s, "#132921", s * 2);
                root.drawPxText(ctx, bigTxt, bx, by, isRun ? hdrCol : "#68987c", s * 2);

                // Progress bar
                const barY = oy + 36 * s;
                const barW = (gridW - 8) * s;
                ctx.fillStyle = "#182e25";
                ctx.fillRect(ox + 4 * s, barY, barW, 5 * s);
                ctx.fillStyle = hdrCol;
                ctx.fillRect(ox + 4 * s, barY, Math.round(barW * prog), 5 * s);

                const sub = !it ? "NO TIMER" : isRun ? "CLICK PAUSE" : "PAUSED";
                const sw = root.pxTextWidth(sub);
                root.drawPxText(ctx, sub, ox + Math.floor((gridW - sw) / 2) * s, oy + 47 * s, "#528a6b", s);
            } else {
                // MEDIA mode: NOW.PLAY + title + 10-bar green phosphor spectrum + progress
                const isPlay = Lyrics.playing;
                root.drawPxText(ctx, isPlay ? "NOW.PLAY" : "MEDIA", ox + 2 * s, oy + 2 * s, isPlay ? "#7ec99b" : "#dfb462", s);
                root.drawPxText(ctx, "2/3", ox + (gridW - root.pxTextWidth("2/3") - 2) * s, oy + 2 * s, "#528a6b", s);
                ctx.fillStyle = "#1d352c";
                ctx.fillRect(ox + 2 * s, oy + 9 * s, (gridW - 4) * s, s);

                const rawTitle = root.sanitizePx(Lyrics.title || Lyrics.artist, 15);
                const tLine = rawTitle !== "" ? rawTitle : (isPlay ? "AUDIO STREAM" : "NO MEDIA");
                root.drawPxText(ctx, tLine, ox + 2 * s, oy + 13 * s, "#9cd6b2", s);

                // 10-bar green phosphor spectrum
                const bars = 10;
                const barBaseY = oy + 44 * s;
                const maxH = 18;
                const lvl = isPlay ? Math.max(0.24, Bass.level) : 0.10;
                for (let b = 0; b < bars; b++) {
                    const wave = isPlay ? (0.45 + 0.55 * Math.abs(Math.sin(root.crtTick * 0.42 + b * 0.85))) : 0.12;
                    const hUnits = Math.max(2, Math.min(maxH, Math.round(lvl * wave * maxH)));
                    const bx = ox + (4 + b * 8) * s;
                    for (let seg = 0; seg < hUnits; seg += 2) {
                        ctx.fillStyle = seg >= 14 ? "#dfb462" : seg >= 8 ? "#7ec99b" : "#448f68";
                        ctx.fillRect(bx, barBaseY - (seg + 2) * s, 6 * s, s * 1.5);
                    }
                }

                // Track progress bar
                const prog = (Lyrics.length > 0 && Lyrics.position >= 0) ? Math.max(0, Math.min(1, Lyrics.position / Lyrics.length)) : 0;
                const pBarW = (gridW - 4) * s;
                ctx.fillStyle = "#182e25";
                ctx.fillRect(ox + 2 * s, oy + 49 * s, pBarW, 4 * s);
                ctx.fillStyle = "#6eb88d";
                ctx.fillRect(ox + 2 * s, oy + 49 * s, Math.round(pBarW * prog), 4 * s);
            }

            // Subtle CRT scanlines across the phosphor glass
            ctx.fillStyle = "#000000";
            ctx.globalAlpha = 0.18;
            for (let sy = 0; sy < height; sy += Math.max(3, s * 2))
                ctx.fillRect(0, sy, width, 1);
            ctx.globalAlpha = 1.0;

            // Deep recessed inner bezel shadow (top & left heavier, bottom/right softer) so glass sits INSIDE the monitor
            const topSh = ctx.createLinearGradient(0, 0, 0, 14);
            topSh.addColorStop(0.0, "rgba(0, 0, 0, 0.62)");
            topSh.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
            ctx.fillStyle = topSh;
            ctx.fillRect(0, 0, width, 14);

            const botSh = ctx.createLinearGradient(0, height - 10, 0, height);
            botSh.addColorStop(0.0, "rgba(0, 0, 0, 0.0)");
            botSh.addColorStop(1.0, "rgba(0, 0, 0, 0.45)");
            ctx.fillStyle = botSh;
            ctx.fillRect(0, height - 10, width, 10);

            const leftSh = ctx.createLinearGradient(0, 0, 12, 0);
            leftSh.addColorStop(0.0, "rgba(0, 0, 0, 0.52)");
            leftSh.addColorStop(1.0, "rgba(0, 0, 0, 0.0)");
            ctx.fillStyle = leftSh;
            ctx.fillRect(0, 0, 12, height);

            const rightSh = ctx.createLinearGradient(width - 12, 0, width, 0);
            rightSh.addColorStop(0.0, "rgba(0, 0, 0, 0.0)");
            rightSh.addColorStop(1.0, "rgba(0, 0, 0, 0.45)");
            ctx.fillStyle = rightSh;
            ctx.fillRect(width - 12, 0, 12, height);

            ctx.restore();
        }
    }

    // 2. Built-in Second PVM Studio Monitor Screen (right of main CRT: 946..1076, 488..585)
    // Click cycles: SYS.MON (1/3) -> NET.MON (2/3) -> AUD.MON (3/3)
    Canvas {
        id: deskTelemetryCanvas
        visible: root.monitorOn
        x: Math.round(((946.0 / 1344.0) - root.coverOffset.x) * root.artScaleX)
        y: Math.round(((488.0 / 756.0) - root.coverOffset.y) * root.artScaleY)
        width: Math.round((130.0 / 1344.0) * root.artScaleX)
        height: Math.round((97.0 / 756.0) * root.artScaleY)
        smooth: false
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            // Compact pixel grid tailored to the square PVM glass (66 x 39 logical art pixels)
            const gridW = 66;
            const gridH = 39;
            const s = Math.max(2, Math.floor(Math.min((width - 8) / gridW, (height - 8) / gridH)));
            const ox = Math.floor((width - gridW * s) / 2);
            const oy = Math.floor((height - gridH * s) / 2);

            const hdrTitle = root.pvmPage === 1 ? "NET.MON" : root.pvmPage === 2 ? "AUD.MON" : "SYS.MON";
            const pageTxt = (root.pvmPage + 1) + "/3";
            root.drawPxText(ctx, hdrTitle, ox, oy, "#8e7868", s);
            const pw = root.pxTextWidth(pageTxt);
            root.drawPxText(ctx, pageTxt, ox + (gridW - pw) * s, oy, "#7ec2a0", s);
            // Subtle 1-unit horizontal divider
            ctx.fillStyle = "#2b2638";
            ctx.fillRect(ox, oy + 7 * s, gridW * s, s);

            if (root.pvmPage === 2) {
                // AUD.MON: VOL + MIC + 8-bar amber spectrum
                const volPct = Math.round(Math.max(0, Math.min(1.5, Audio.volume)) * 100);
                const volRows = [
                    { "lbl": "VOL", "val": Math.min(1, Audio.volume), "txt": Audio.muted ? "MUTE" : (volPct + "%"), "col": Audio.muted ? "#e06c68" : "#f2c46c" },
                    { "lbl": "MIC", "val": Audio.micMuted ? 0 : 1, "txt": Audio.micMuted ? "OFF" : "ON", "col": Audio.micMuted ? "#8e7868" : "#7ec2a0" }
                ];
                for (let i = 0; i < volRows.length; i++) {
                    const row = volRows[i];
                    const y = oy + (10 + i * 7) * s;
                    root.drawPxText(ctx, row.lbl, ox, y, row.col, s);
                    const lit = Math.max(0, Math.min(6, Math.round(row.val * 6)));
                    for (let b = 0; b < 6; b++) {
                        const bx = ox + (18 + b * 4) * s;
                        ctx.fillStyle = b < lit ? row.col : "#221e2e";
                        ctx.fillRect(bx, y, 3 * s, 5 * s);
                    }
                    const vw = root.pxTextWidth(row.txt);
                    root.drawPxText(ctx, row.txt, ox + (gridW - vw) * s, y, "#e2d6c8", s);
                }
                // 8-bar warm amber audio spectrum
                const isPlay = Lyrics.playing;
                const lvl = isPlay ? Math.max(0.25, Bass.level) : 0.08;
                for (let b = 0; b < 8; b++) {
                    const wave = isPlay ? (0.4 + 0.6 * Math.abs(Math.sin(root.crtTick * 0.45 + b * 0.9))) : 0.15;
                    const hUnits = Math.max(1, Math.min(11, Math.round(lvl * wave * 11)));
                    const bx = ox + (2 + b * 8) * s;
                    ctx.fillStyle = hUnits > 8 ? "#e06c68" : "#f2c46c";
                    ctx.fillRect(bx, oy + (38 - hUnits) * s, 6 * s, hUnits * s);
                }
            } else {
                const netOk = Wifi.online || !!Wifi.connected || !!Wifi.wiredDevice;
                const netSig = Wifi.connected ? Math.round(Wifi.strength * 100) : (Wifi.wiredDevice ? 100 : 0);
                const rows = root.pvmPage === 1 ? [
                    { "lbl": "DL",  "val": Math.min(1, root.netRxRate / 2097152), "txt": root.netRxLabel, "col": "#7ec2a0" },
                    { "lbl": "UL",  "val": Math.min(1, root.netTxRate / 1048576), "txt": root.netTxLabel, "col": "#b896d8" },
                    { "lbl": "NET", "val": netSig / 100.0, "txt": Wifi.connected ? (netSig + "%") : (Wifi.wiredDevice ? "ETH" : (netOk ? "OK" : "OFF")), "col": netOk ? "#e09c50" : "#e06c68" },
                    { "lbl": "BAT", "val": Power.percent / 100.0, "txt": Power.hasBattery ? (Power.percent + "%") : "AC", "col": Power.percent <= 20 && Power.discharging ? "#e06c68" : "#7ec2a0" }
                ] : [
                    { "lbl": "CPU", "val": root.cpuLoad, "txt": Math.round(root.cpuLoad * 100) + "%", "col": root.cpuLoad > 0.8 ? "#e06c68" : "#e09c50" },
                    { "lbl": "GPU", "val": root.gpuLoad, "txt": root.gpuTemp >= 0 ? (root.gpuTemp + "°") : (Math.round(root.gpuLoad * 100) + "%"), "col": root.gpuTemp >= 80 ? "#e06c68" : "#7ec2a0" },
                    { "lbl": "RAM", "val": root.ramRatio, "txt": root.ramLabel, "col": "#b896d8" },
                    { "lbl": "SSD", "val": root.ssdPct / 100.0, "txt": root.ssdLabel, "col": "#d4846c" }
                ];

                for (let i = 0; i < rows.length; i++) {
                    const row = rows[i];
                    const y = oy + (10 + i * 7) * s;
                    // Label (0..14)
                    root.drawPxText(ctx, row.lbl, ox, y, row.col, s);
                    // 6 chunky 3x5 LED blocks (x = 18..42, 1-unit spacing)
                    const lit = Math.max(0, Math.min(6, Math.round(row.val * 6)));
                    for (let b = 0; b < 6; b++) {
                        const bx = ox + (18 + b * 4) * s;
                        ctx.fillStyle = b < lit ? row.col : "#221e2e";
                        ctx.fillRect(bx, y, 3 * s, 5 * s);
                        if (b < lit) {
                            ctx.fillStyle = "#fff4dc";
                            ctx.globalAlpha = 0.25;
                            ctx.fillRect(bx, y, 3 * s, s);
                            ctx.globalAlpha = 1.0;
                        }
                    }
                    // Right-aligned crisp bitmap value (x = 46..66)
                    const vw = root.pxTextWidth(row.txt);
                    root.drawPxText(ctx, row.txt, ox + (gridW - vw) * s, y, "#e2d6c8", s);
                }
            }

            // Subtle CRT scanlines across the PVM glass
            ctx.fillStyle = "#000000";
            ctx.globalAlpha = 0.16;
            for (let sy = 0; sy < height; sy += Math.max(3, s * 2))
                ctx.fillRect(0, sy, width, 1);
            ctx.globalAlpha = 1.0;
        }
    }

    // 3. Animated floating pixel "Zzz" above the sleeping purple cat when curtains are closed
    Canvas {
        id: catZzzCanvas
        property int phase: 0
        visible: root.curtainsLevel > 0.82 && baseImg.status === Image.Ready && !Motion.still
        x: Math.round(((550.0 / 1344.0) - root.coverOffset.x) * root.artScaleX)
        y: Math.round(((382.0 / 756.0) - root.coverOffset.y) * root.artScaleY)
        width: Math.round((72.0 / 1344.0) * root.artScaleX)
        height: Math.round((64.0 / 756.0) * root.artScaleY)
        smooth: false
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const s = Math.max(2, Math.floor(width / 28));
            const p = catZzzCanvas.phase;
            // Gentle floating 3-step Zzz ladder
            if (p >= 1) {
                ctx.globalAlpha = 0.65;
                root.drawPxText(ctx, "Z", 3 * s, height - 8 * s, "#c8b4dc", s);
            }
            if (p >= 2) {
                ctx.globalAlpha = 0.85;
                root.drawPxText(ctx, "Z", 10 * s, height - 15 * s, "#dfd0ec", s);
            }
            if (p >= 3) {
                ctx.globalAlpha = 0.55;
                root.drawPxText(ctx, "Z", 17 * s, height - 22 * s, "#b89ec9", s);
            }
            ctx.globalAlpha = 1.0;
        }
        Timer {
            running: catZzzCanvas.visible && !root.paused
            interval: 650
            repeat: true
            onTriggered: {
                catZzzCanvas.phase = (catZzzCanvas.phase + 1) % 4;
                catZzzCanvas.requestPaint();
            }
        }
    }
}
