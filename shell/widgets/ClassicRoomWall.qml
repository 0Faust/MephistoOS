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
    readonly property bool paused: Motion.still || Power.eco || Shell.stillScreen(screenName)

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
    readonly property bool hasRoomProps: baseImg.status === Image.Ready
    property int lampMode: 2 // 2 = bright warm, 1 = dim nightlight, 0 = off
    property real lampLevel: lampMode === 2 ? 1.0 : lampMode === 1 ? 0.45 : 0.0
    Behavior on lampLevel {
        NumberAnimation {
            duration: Motion.ms(320)
            easing.type: Easing.OutCubic
        }
    }
    property int clockMode: 0 // 0 = HH:MM, 1 = DD.MM
    property int roomAnimTick: 0
    property string eqState: "12,14,16,18,16,14,16,14,12,10"
    function eqVal(idx) {
        const parts = root.eqState.split(",");
        return idx < parts.length ? (Number(parts[idx]) || 10) / 100.0 : 0.10;
    }
    function stepEq() {
        const playing = Lyrics.playing;
        // Bass.level is integer 0..3; normalize properly to 0..1 and combine with mid/hi bands
        const low = playing ? Math.min(1.0, (Bass.level / 3.0) * 0.65 + Bass.flash * 0.25 + Bass.dense * 0.25) : 0.0;
        const mid = playing ? Math.min(1.0, Bass.midPrev * 1.15 + Bass.dense * 0.22) : 0.0;
        const hi  = playing ? Math.min(1.0, Bass.hiPrev * 1.25 + Bass.crack * 0.30) : 0.0;
        const t = root.crtTick * 0.22;
        const prev = root.eqState.split(",");
        const next = [];
        for (let i = 0; i < 10; i++) {
            const cur = i < prev.length ? (Number(prev[i]) || 10) / 100.0 : 0.10;
            let goal = 0.08;
            if (playing) {
                // Smooth frequency distribution: bars 0-2 bass, 3-6 mids, 7-9 treble
                const band = i < 3 ? low : (i < 7 ? mid : hi);
                // Natural multi-harmonic curve so bars breathe smoothly even in soft passages (0.18..0.92)
                const shape = 0.55 + 0.28 * Math.sin(t * (1.1 + i * 0.17) + i * 1.35) + 0.17 * Math.cos(t * 0.73 - i * 0.9);
                const floor = 0.20 + 0.12 * (1.0 - Math.abs(i - 4.5) / 5.0);
                goal = Math.max(0.12, Math.min(0.95, floor * shape + band * 0.68 * shape));
            }
            // Classic Hi-Fi VU ballistics: responsive rise (0.38), silky gravity fall (0.16)
            const k = goal > cur ? 0.38 : 0.16;
            next.push(String(Math.round((cur + (goal - cur) * k) * 100)));
        }
        root.eqState = next.join(",");
    }
    readonly property rect mainCrtRect: Qt.rect(mainCrtCanvas.x, mainCrtCanvas.y, mainCrtCanvas.width, mainCrtCanvas.height)
    readonly property rect pvmCrtRect: Qt.rect(deskTelemetryCanvas.x, deskTelemetryCanvas.y, deskTelemetryCanvas.width, deskTelemetryCanvas.height)
    readonly property rect clockRect: Qt.rect(clockCanvas.x, clockCanvas.y, clockCanvas.width, clockCanvas.height)
    readonly property rect lampRect: Qt.rect(
        Math.round(((216.0 / 1344.0) - root.coverOffset.x) * root.artScaleX),
        Math.round(((432.0 / 756.0) - root.coverOffset.y) * root.artScaleY),
        Math.round((148.0 / 1344.0) * root.artScaleX),
        Math.round((208.0 / 756.0) * root.artScaleY)
    )
    readonly property rect radioRect: Qt.rect(
        Math.round(((90.0 / 1344.0) - root.coverOffset.x) * root.artScaleX),
        Math.round(((248.0 / 756.0) - root.coverOffset.y) * root.artScaleY),
        Math.round((142.0 / 1344.0) * root.artScaleX),
        Math.round((76.0 / 756.0) * root.artScaleY)
    )
    readonly property rect notebookRect: Qt.rect(
        Math.round(((196.0 / 1344.0) - root.coverOffset.x) * root.artScaleX),
        Math.round(((650.0 / 756.0) - root.coverOffset.y) * root.artScaleY),
        Math.round((186.0 / 1344.0) * root.artScaleX),
        Math.round((70.0 / 756.0) * root.artScaleY)
    )
    readonly property rect curtainLRect: Qt.rect(
        Math.round(((294.0 / 1344.0) - root.coverOffset.x) * root.artScaleX),
        Math.round(((52.0 / 756.0) - root.coverOffset.y) * root.artScaleY),
        Math.round((114.0 / 1344.0) * root.artScaleX),
        Math.round((380.0 / 756.0) * root.artScaleY)
    )
    readonly property rect curtainRRect: Qt.rect(
        Math.round(((1152.0 / 1344.0) - root.coverOffset.x) * root.artScaleX),
        Math.round(((52.0 / 756.0) - root.coverOffset.y) * root.artScaleY),
        Math.round((128.0 / 1344.0) * root.artScaleX),
        Math.round((520.0 / 756.0) * root.artScaleY)
    )
    function handleLampClick() {
        root.lampMode = (root.lampMode + 2) % 3;
    }
    function handleClockClick() {
        root.clockMode = (root.clockMode + 1) % 2;
        if (clockCanvas.visible)
            clockCanvas.requestPaint();
    }
    function handleRadioClick() {
        if (Lyrics.player)
            Lyrics.player.togglePlaying();
    }
    function handleNotebookClick() {
        Shell.toggleNotes();
    }
    function handleCurtainsClick() {
        Config.wallpaper.classicRoomBlinds = !Config.wallpaper.classicRoomBlinds;
    }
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
        property real lampOn: root.lampLevel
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
    // Shared 3.5 FPS room tick for coffee steam (0% CPU when paused/hidden)
    Timer {
        interval: 280
        running: root.hasRoomProps && root.visible && !root.paused && !Motion.still
        repeat: true
        onTriggered: root.roomAnimTick = (root.roomAnimTick + 1) % 48
    }
    // 12 FPS smooth VU tick ONLY while music is actively playing on a spectrum screen
    Timer {
        interval: 80
        running: root.crtFastTick
        repeat: true
        onTriggered: {
            root.crtTick = (root.crtTick + 1) % 1000;
            root.stepEq();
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

    // 1. Built-in Desk Clock Glass (drawn INSIDE the room's own painted retro clock: 496..616, 588..630)
    Canvas {
        id: clockCanvas
        visible: root.monitorOn
        x: Math.round(((496.0 / 1344.0) - root.coverOffset.x) * root.artScaleX)
        y: Math.round(((588.0 / 756.0) - root.coverOffset.y) * root.artScaleY)
        width: Math.round((120.0 / 1344.0) * root.artScaleX)
        height: Math.round((42.0 / 756.0) * root.artScaleY)
        smooth: false
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            const tStr = root.clockMode === 1 ? Qt.formatDate(new Date(), "dd.MM") : (root.clockTime || "00:00");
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

    // 1.5. Built-in Main Center CRT Monitor Screen (791..957, 466..590 in 1344x756 art)
    // Draws crisp phosphor UI directly onto the artist-drawn clean curved CRT glass (matches SYS.MON!)
    Canvas {
        id: mainCrtCanvas
        visible: root.monitorOn
        x: Math.round(((791.0 / 1344.0) - root.coverOffset.x) * root.artScaleX)
        y: Math.round(((466.0 / 756.0) - root.coverOffset.y) * root.artScaleY)
        width: Math.round((166.0 / 1344.0) * root.artScaleX)
        height: Math.round((124.0 / 756.0) * root.artScaleY)
        smooth: false
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: if (visible) requestPaint()
        onHeightChanged: if (visible) requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);

            const gridW = 84;
            const gridH = 58;
            const s = Math.max(2, Math.floor(Math.min((width - 10) / gridW, (height - 10) / gridH)));
            const ox = Math.floor((width - gridW * s) / 2);
            const oy = Math.floor((height - gridH * s) / 2);

            if (root.mainMode === "term") {
                const ws = Niri.activeWorkspace(root.screenName);
                const wsNum = ws ? ws.idx : 1;
                const winCount = Niri.windows ? Niri.windows.length : 0;
                const foc = Niri.focusedWindow;
                const appRaw = foc && foc.app_id ? String(foc.app_id).split(".").pop() : "DESKTOP";
                const appName = root.sanitizePx(appRaw, 11) || "DESKTOP";
                const netOk = Wifi.online || !!Wifi.connected || !!Wifi.wiredDevice;
                const netTxt = Wifi.connected ? ("WIFI " + Math.round(Wifi.strength * 100) + "%") : (Wifi.wiredDevice ? "ETH OK" : (netOk ? "ONLINE" : "OFFLINE"));
                const volTxt = Audio.muted ? "MUTE" : (Math.round(Math.max(0, Math.min(1.5, Audio.volume)) * 100) + "%");

                // Header bar (vintage phosphor palette matching SYS.MON's luminance)
                root.drawPxText(ctx, "MEPH.OS", ox + 2 * s, oy + 2 * s, "#72be92", s);
                const wsTxt = "WS " + wsNum + " 1/3";
                root.drawPxText(ctx, wsTxt, ox + (gridW - root.pxTextWidth(wsTxt) - 2) * s, oy + 2 * s, "#528a6b", s);
                ctx.fillStyle = "#1d352c";
                ctx.fillRect(ox + 2 * s, oy + 9 * s, (gridW - 4) * s, s);

                // Clean live terminal readout rows
                root.drawPxText(ctx, "> APP " + appName, ox + 2 * s, oy + 13 * s, "#a4dcb9", s);
                root.drawPxText(ctx, "> WIN " + winCount + " OPEN", ox + 2 * s, oy + 22 * s, "#6cb289", s);
                root.drawPxText(ctx, "> NET " + netTxt, ox + 2 * s, oy + 31 * s, "#6cb289", s);
                root.drawPxText(ctx, "> VOL " + volTxt, ox + 2 * s, oy + 40 * s, "#6cb289", s);

                // Blinking phosphor prompt at bottom
                const py = oy + 50 * s;
                root.drawPxText(ctx, ">", ox + 2 * s, py, "#82ce9f", s);
                if (root.cursorOn) {
                    ctx.fillStyle = "#82ce9f";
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
                const hdrCol = isRest ? "#82ce9f" : "#dfb462";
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
                root.drawPxText(ctx, isPlay ? "NOW.PLAY" : "MEDIA", ox + 2 * s, oy + 2 * s, isPlay ? "#82ce9f" : "#dfb462", s);
                root.drawPxText(ctx, "2/3", ox + (gridW - root.pxTextWidth("2/3") - 2) * s, oy + 2 * s, "#528a6b", s);
                ctx.fillStyle = "#1d352c";
                ctx.fillRect(ox + 2 * s, oy + 9 * s, (gridW - 4) * s, s);

                const rawTitle = root.sanitizePx(Lyrics.title || Lyrics.artist, 15);
                const tLine = rawTitle !== "" ? rawTitle : (isPlay ? "AUDIO STREAM" : "NO MEDIA");
                root.drawPxText(ctx, tLine, ox + 2 * s, oy + 13 * s, "#a4dcb9", s);

                // 10-bar green phosphor spectrum (smooth VU ballistics)
                const bars = 10;
                const barBaseY = oy + 44 * s;
                const maxH = 18;
                for (let b = 0; b < bars; b++) {
                    const val = root.eqVal(b);
                    const hUnits = Math.max(2, Math.min(maxH, Math.round(val * maxH)));
                    const bx = ox + (4 + b * 8) * s;
                    for (let seg = 0; seg < hUnits; seg += 2) {
                        ctx.fillStyle = seg >= 14 ? "#dfb462" : seg >= 8 ? "#82ce9f" : "#448f68";
                        ctx.fillRect(bx, barBaseY - (seg + 2) * s, 6 * s, s * 1.5);
                    }
                }

                // Track progress bar
                const prog = (Lyrics.length > 0 && Lyrics.position >= 0) ? Math.max(0, Math.min(1, Lyrics.position / Lyrics.length)) : 0;
                const pBarW = (gridW - 4) * s;
                ctx.fillStyle = "#182e25";
                ctx.fillRect(ox + 2 * s, oy + 49 * s, pBarW, 4 * s);
                ctx.fillStyle = "#72be92";
                ctx.fillRect(ox + 2 * s, oy + 49 * s, Math.round(pBarW * prog), 4 * s);
            }

            // Subtle CRT scanlines across the glass (matches SYS.MON)
            ctx.fillStyle = "#000000";
            ctx.globalAlpha = 0.16;
            for (let sy = 0; sy < height; sy += Math.max(3, s * 2))
                ctx.fillRect(0, sy, width, 1);
            ctx.globalAlpha = 1.0;
        }
    }

    // 2. Built-in Second PVM Studio Monitor Screen (right of main CRT: 1030..1152, 514..606)
    // Click cycles: SYS.MON (1/3) -> NET.MON (2/3) -> AUD.MON (3/3)
    Canvas {
        id: deskTelemetryCanvas
        visible: root.monitorOn
        x: Math.round(((1030.0 / 1344.0) - root.coverOffset.x) * root.artScaleX)
        y: Math.round(((514.0 / 756.0) - root.coverOffset.y) * root.artScaleY)
        width: Math.round((122.0 / 1344.0) * root.artScaleX)
        height: Math.round((92.0 / 756.0) * root.artScaleY)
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
                // 8-bar warm amber audio spectrum (smooth VU ballistics)
                for (let b = 0; b < 8; b++) {
                    const val = root.eqVal(b);
                    const hUnits = Math.max(1, Math.min(11, Math.round(val * 11)));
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

    // 3. Subtle diegetic coffee steam rising cleanly from the mug (zero flicker: synchronous decode)
    Image {
        id: roomSteamImg
        readonly property int frame: root.roomAnimTick % 6
        visible: root.hasRoomProps && !Motion.still
        opacity: 0.44
        x: Math.round(((658.0 / 1344.0) - root.coverOffset.x) * root.artScaleX)
        y: Math.round(((534.0 / 756.0) - root.coverOffset.y) * root.artScaleY)
        width: Math.round((46.0 / 1344.0) * root.artScaleX)
        height: Math.round((58.0 / 756.0) * root.artScaleY)
        source: visible ? Qt.resolvedUrl("../assets/classic/room_steam_sheet.png") : ""
        sourceSize: Qt.size(144, 30)
        sourceClipRect: Qt.rect(frame * 24, 0, 24, 30)
        smooth: false
        mipmap: false
        asynchronous: false
    }
}
