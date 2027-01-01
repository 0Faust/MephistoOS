import QtQuick
import qs.config
import qs.services
import "StudioFont.js" as Font

// What the studio's screens show, drawn small (one pixel here is one pixel of the room): the
// shader (shaders/classic_studio.frag) puts each part behind its glass. One picture of 192x104:
//   crt 0,0 106x80 · pvm 108,0 76x57 · clock 108,58 54x17 · air 108,77 51x16 · radio 0,82 49x7 · tape 52,82 25x14
// Only the part that changed is drawn again: draw("crt pvm …").
Canvas {
    id: root

    required property var studio             // widgets/ClassicStudio
    readonly property var stats: studio.stats
    property var dirty: ({})
    property int scroll: 0                   // the radio's line and a long title move by it
    property int reel: 0
    property var bars: new Array(16).fill(0)

    readonly property color ink: "#06100d"
    readonly property var green: ["#123526", "#1f6a48", "#3fb37a", "#8ff0b4", "#d6ffe2"]
    readonly property var amber: ["#3a2410", "#8a5320", "#e39a3c", "#ffcf7d", "#fff0c8"]
    readonly property var rose: ["#3b1330", "#8c2b5f", "#ea5a93", "#ff9dbd", "#ffe0ea"]

    width: 192
    height: 104
    smooth: false
    antialiasing: false
    renderStrategy: Canvas.Immediate

    // drawn with the scene's next step (ClassicStudio.step); at once when it stands still or `now`
    property bool due: false
    function draw(what, now) {
        for (const w of what.split(" "))
            dirty[w] = true;
        if (now || !studio.awake)
            requestPaint();
        else
            due = true;
    }
    function paintDue() {
        if (due)
            requestPaint();
    }
    function all() {
        draw("crt pvm clock air radio tape", true);
    }
    // the music's bars follow the sound: up at once, down slower
    function hear(levels) {
        const on = Lyrics.playing && levels && levels.length;
        bars = bars.map((was, i) => {
            const v = on ? Math.max(0, Math.min(1, Number(levels[Math.floor(i * levels.length / 16)]) || 0)) : 0;
            return v > was ? was + (v - was) * 0.75 : Math.max(0, was - 0.09);
        });
    }
    Component.onCompleted: all()

    onPaint: {
        const c = getContext("2d"), d = dirty;
        dirty = {};
        due = false;
        // a new canvas, or one whose picture was dropped: everything
        if (!root.begun || Object.keys(d).length === 0) {
            root.begun = true;
            for (const k of ["crt", "pvm", "clock", "air", "radio", "tape"])
                d[k] = true;
        }
        if (d.crt)
            paintCrt(c);
        if (d.pvm)
            paintPvm(c);
        if (d.clock)
            paintClock(c);
        if (d.air)
            paintAir(c);
        if (d.radio)
            paintRadio(c);
        if (d.tape)
            paintTape(c);
    }
    property bool begun: false
    function box(c, x, y, w, h, color) {
        c.fillStyle = color;
        c.fillRect(Math.floor(x), Math.floor(y), Math.floor(w), Math.floor(h));
    }
    function flush(c, text, x, y, color, s) {
        Font.draw(c, text, x - Font.width(text) * (s || 1), y, color, s);
    }
    function middle(c, text, x, y, color, s) {
        Font.draw(c, text, Math.floor(x - Font.width(text) * (s || 1) / 2), y, color, s);
    }
    function pct(v) {
        return Math.round(v * 100) + "%";
    }

    // ---- the big monitor: the desk, the music, the timer ----
    readonly property var crtTabs: [I18n.t("СТОЛ", "DESK"), I18n.t("МУЗЫКА", "MUSIC"), I18n.t("ФОКУС", "FOCUS")]
    readonly property var crtTabX: [3, 34, 70, 103]
    function paintCrt(c) {
        const page = studio.crtPage, p = [green, rose, amber][page];
        box(c, 0, 0, 106, 80, studio.screensOn ? Qt.darker(p[0], 2.2) : "#07070b");
        if (!studio.screensOn)
            return;
        for (let i = 0; i < 3; i++) {
            const x = crtTabX[i], w = crtTabX[i + 1] - x - 1;
            box(c, x, 4, w, 9, i === page ? p[2] : p[0]);
            middle(c, crtTabs[i], x + w / 2, 6, i === page ? ink : p[2]);
        }
        box(c, 3, 13, 100, 1, p[2]);
        if (page === 0)
            paintDesk(c, p);
        else if (page === 1)
            paintMusic(c, p);
        else
            paintFocus(c, p);
    }
    function paintDesk(c, p) {
        const ws = Niri.activeWorkspace(studio.screenName), w = Niri.focusedWindow;
        const app = Font.clean(w && w.app_id ? String(w.app_id).split(".").pop() : "") || I18n.t("РАБОЧИЙ СТОЛ", "DESKTOP");
        const here = Niri.windows.filter(x => ws && x.workspace_id === ws.id).length;
        const net = Wifi.connected ? "WI-FI " + Math.round(Wifi.strength * 100) + "%" : Wifi.wiredDevice ? I18n.t("КАБЕЛЬ", "CABLE") : Wifi.online ? I18n.t("ЕСТЬ", "ONLINE") : I18n.t("НЕТ", "OFF");
        const rows = [
            [I18n.t("СТОЛ", "DESK"), (ws ? ws.idx : 1) + I18n.t(" · ОКОН ", " · WIN ") + here],
            [I18n.t("СЕТЬ", "NET"), net],
            [I18n.t("ЗВУК", "VOL"), Audio.muted ? I18n.t("ВЫКЛ", "MUTE") : pct(Audio.volume)]
        ];
        if (Power.hasBattery)
            rows.push([I18n.t("ЗАРЯД", "BATT"), Power.percent + "%" + (Power.discharging ? "" : " +")]);
        Font.draw(c, "> " + Font.cut(app, 86), 6, 18, p[4]);
        rows.forEach((r, i) => {
            const y = 29 + i * 9, x = 6 + Font.width(r[0]) + 3, e = 100 - Font.width(r[1]) - 3;
            Font.draw(c, r[0], 6, y, p[2]);
            for (let d = x + (x % 2); d < e; d += 3)
                box(c, d, y + 4, 1, 1, p[1]);
            flush(c, r[1], 100, y, p[3]);
        });
        Font.draw(c, ">", 6, 67, p[3]);
        if (studio.blink)
            box(c, 12, 67, 4, 5, p[3]);
    }
    function paintMusic(c, p) {
        const name = Font.clean(Lyrics.title) || I18n.t("ТИШИНА", "SILENCE"), who = Font.clean(Lyrics.artist);
        const w = Font.width(name);
        if (w <= 94)
            Font.draw(c, name, 6, 18, p[4]);
        else {
            // a long name walks by, its tail followed by its head
            const loop = w + 14, x = 6 - scroll % loop;
            Font.draw(c, name, x, 18, p[4], 1, 6, 100);
            Font.draw(c, name, x + loop, 18, p[4], 1, 6, 100);
        }
        Font.draw(c, Font.cut(who || (Lyrics.player ? "" : I18n.t("ВКЛЮЧИ ЧТО-НИБУДЬ", "PLAY SOMETHING")), 94), 6, 26, p[2]);
        for (let i = 0; i < 16; i++) {
            const n = Math.round(bars[i] * 13), x = 6 + i * 6;
            for (let k = 0; k < 13; k++)
                if (k < n || k === 0)
                    box(c, x, 61 - k * 2, 5, 1, k > 9 ? p[4] : k > 5 ? p[3] : p[2]);
        }
        const k = Lyrics.length > 0 ? Math.max(0, Math.min(1, Lyrics.position / Lyrics.length)) : 0;
        if (Lyrics.playing) {
            box(c, 6, 67, 2, 5, p[4]);
            box(c, 9, 67, 2, 5, p[4]);
        } else
            for (let i = 0; i < 3; i++)
                box(c, 6 + i, 67 + i, 1, 5 - i * 2, p[4]);
        box(c, 15, 69, 85, 1, p[1]);
        box(c, 15, 69, 85 * k, 1, p[3]);
        box(c, 14 + 84 * k, 68, 2, 3, p[4]);
    }
    function paintFocus(c, p) {
        const it = studio.timer;
        const run = it && (it.kind === "stopwatch" ? it.start > 0 : it.end > 0);
        const now = Date.now(), watch = it && it.kind === "stopwatch";
        const text = it ? Timers.clock(watch ? Timers.elapsed(it, now) : Timers.left(it, now)) : "25:00";
        const rest = it && it.kind === "pomodoro" && it.phase === "rest";
        const head = !it ? I18n.t("ПОМОДОРО", "POMODORO") : rest ? I18n.t("ПЕРЕРЫВ", "BREAK") : it.kind === "pomodoro" ? I18n.t("РАБОТА · КРУГ ", "WORK · ROUND ") + it.round : Font.cut(Font.clean(it.label), 92) || (watch ? I18n.t("СЕКУНДОМЕР", "STOPWATCH") : I18n.t("ТАЙМЕР", "TIMER"));
        middle(c, head, 53, 19, rest ? green[3] : p[3]);
        const s = Font.width(text) > 30 ? 2 : 3;
        middle(c, text, 53, 30 + (3 - s) * 2, run ? p[4] : p[2], s);
        const k = it && it.total > 0 ? 1 - Timers.left(it, now) / it.total : 0;
        box(c, 8, 52, 90, 4, p[0]);
        box(c, 8, 52, 90 * Math.max(0, Math.min(1, k)), 4, rest ? green[2] : p[2]);
        middle(c, !it ? I18n.t("НАЖМИ — НАЧАТЬ", "CLICK TO START") : run ? I18n.t("НАЖМИ — ПАУЗА", "CLICK TO PAUSE") : I18n.t("НАЖМИ — ДАЛЬШЕ", "CLICK TO RESUME"), 53, 64, p[2]);
    }

    // ---- the little monitor: the machine, the network, the sound ----
    function paintPvm(c) {
        const page = studio.pvmPage, p = amber;
        box(c, 108, 0, 76, 57, studio.screensOn ? "#150d0c" : "#07070b");
        if (!studio.screensOn)
            return;
        const x = 112, r = 180;
        Font.draw(c, [I18n.t("СИСТЕМА", "SYSTEM"), I18n.t("СЕТЬ", "NETWORK"), I18n.t("ЗВУК", "SOUND")][page], x, 4, p[3]);
        for (let i = 0; i < 3; i++)
            box(c, r - 11 + i * 4, 5, 3, 3, i === page ? p[3] : p[0]);
        box(c, x, 11, 68, 1, p[1]);
        if (page === 0) {
            const rows = [["CPU", stats.cpu, pct(stats.cpu), "#ffb14a"], ["GPU", stats.gpu, stats.gpuTemp > 0 ? stats.gpuTemp + "°" : pct(stats.gpu), "#63d6a4"],
                ["RAM", stats.ram, stats.ramText, "#c99bf2"], ["SSD", stats.disk, stats.diskText, "#ff8d6b"]];
            rows.forEach((q, i) => {
                const y = 15 + i * 7;
                Font.draw(c, q[0], x, y, q[3]);
                const lit = Math.max(q[1] > 0.01 ? 1 : 0, Math.round(q[1] * 8));
                for (let b = 0; b < 8; b++)
                    box(c, x + 17 + b * 3, y, 2, 5, b < lit ? (q[1] > 0.9 ? "#ff5d5d" : q[3]) : "#2b1d1a");
                flush(c, q[2], r, y, p[4]);
            });
            // the processor's last minute
            graph(c, stats.cpuPast, 1, x, 53, 68, 8, "#ffb14a", "#4a2c12");
        } else if (page === 1) {
            const top = Math.max(65536, ...stats.downPast, ...stats.upPast);
            Font.draw(c, "<", x, 15, "#63d6a4");
            Font.draw(c, stats.rate(stats.down), x + 6, 15, p[4]);
            flush(c, stats.rate(stats.up), r - 6, 15, p[4]);
            Font.draw(c, ">", r - 3, 15, "#c99bf2");
            for (let gx = 0; gx < 68; gx += 4)
                for (let gy = 0; gy < 3; gy++)
                    box(c, x + gx, 26 + gy * 9, 1, 1, "#3a2420");
            graph(c, stats.downPast, top, x, 45, 68, 21, "#63d6a4", "#17392c");
            graph(c, stats.upPast, top, x, 45, 68, 21, "#c99bf2", "");
            Font.draw(c, Wifi.connected ? Font.cut(Font.clean(Wifi.connected.ssid || Wifi.connected.name || "") || "WI-FI", 68) : Wifi.wiredDevice ? I18n.t("КАБЕЛЬ", "CABLE") : I18n.t("НЕТ СЕТИ", "OFFLINE"), x, 49, p[2]);
        } else {
            // an oscilloscope: the bands as the waves they are
            for (let gx = 0; gx < 68; gx += 4)
                box(c, x + gx, 26, 1, 1, "#4a2c12");
            let was = 26;
            for (let i = 0; i < 68; i++) {
                const t = scroll * 0.9 + i;
                const v = bars[1] * Math.sin(t * 0.17) * 0.6 + bars[6] * Math.sin(t * 0.47 + 1) * 0.35 + bars[12] * Math.sin(t * 1.3 + 2) * 0.25;
                const y = Math.round(26 - Math.max(-1, Math.min(1, v)) * 11);
                box(c, x + i, Math.min(y, was), 1, Math.abs(y - was) + 1, p[3]);
                was = y;
            }
            const v = Math.min(1, Audio.volume);
            Font.draw(c, Audio.muted ? I18n.t("ТИХО", "MUTE") : pct(Audio.volume), x, 42, p[4]);
            flush(c, I18n.t("МИК ", "MIC ") + (Audio.micMuted ? "-" : "+"), r, 42, Audio.micMuted ? p[1] : "#63d6a4");
            box(c, x, 50, 68, 3, p[0]);
            box(c, x, 50, 68 * v, 3, Audio.muted ? p[1] : p[2]);
        }
    }
    function graph(c, past, top, x, base, w, h, color, under) {
        const n = past.length;
        let was = -1;
        for (let i = 0; i < n; i++) {
            const gx = x + w - (n - i) * 2, v = Math.round(Math.max(0, Math.min(1, past[i] / top)) * (h - 1));
            if (gx < x)
                continue;
            if (under)
                box(c, gx, base - v, 2, v + 1, under);
            box(c, gx, base - v, 2, 1, color);
            if (was >= 0 && Math.abs(v - was) > 1)
                box(c, gx, base - Math.max(v, was), 1, Math.abs(v - was), color);
            was = v;
        }
    }

    // ---- the clock: the time, the date, the weather ----
    function paintClock(c) {
        box(c, 108, 58, 54, 17, "#120806");
        if (!studio.screensOn)
            return;
        const mode = studio.clockPage, now = new Date();
        const t = mode === 1 ? Qt.formatDate(now, "dd.MM") : mode === 2 && Forecast.now ? Font.clean(Forecast.deg(Forecast.now.temp)) : Qt.formatTime(now, "hh:mm");
        middle(c, t, 135, 62, "#7a2c12", 2);
        middle(c, t, 135, 61, "#ff9a4a", 2);
    }
    // ---- ON AIR: red while a stream or a recording runs, dim red while the microphone is open ----
    function paintAir(c) {
        const lit = studio.onAir;
        box(c, 108, 77, 51, 16, lit ? "#8e1420" : "#241016");
        box(c, 109, 78, 49, 14, lit ? "#d6283a" : "#2f141b");
        const g = { "O": "01110 10001 10001 10001 10001 10001 10001 01110", "N": "10001 11001 11001 10101 10101 10011 10011 10001", "A": "01110 10001 10001 10001 11111 10001 10001 10001", "I": "111 010 010 010 010 010 010 111", "R": "11110 10001 10001 11110 10100 10010 10001 10001" };
        let x = 117;
        for (const l of "ON AIR") {
            if (l === " ") {
                x += 4;
                continue;
            }
            const r = g[l].split(" ");
            c.fillStyle = lit ? "#fff1e2" : "#6b2c35";
            r.forEach((row, j) => {
                for (let i = 0; i < row.length; i++)
                    if (row[i] === "1")
                        c.fillRect(x + i, 81 + j, 1, 1);
            });
            x += r[0].length + 1;
        }
    }
    // ---- the radio: its line of lights and the cassette's two reels ----
    function paintRadio(c) {
        box(c, 0, 82, 49, 7, "#0b1a16");
        const text = Lyrics.playing ? Font.clean(Lyrics.title) || "PLAY" : Lyrics.player ? I18n.t("ПАУЗА", "PAUSE") : Qt.formatTime(new Date(), "hh:mm");
        const w = Font.width(text);
        if (w <= 46)
            middle(c, text, 24.5, 83, "#6fe0b0");
        else
            for (let i = 0; i < 2; i++)
                Font.draw(c, text, 1 - scroll % (w + 12) + i * (w + 12), 83, "#6fe0b0", 1, 1, 48);
    }
    function paintTape(c) {
        box(c, 52, 82, 25, 14, "#15121c");
        box(c, 53, 84, 23, 10, Lyrics.player ? "#3b2c3c" : "#231f2b");
        box(c, 60, 87, 9, 4, "#0f0c14");
        for (const x of [55, 67]) {
            c.fillStyle = "#d8c6b0";
            const ring = reel % 2 ? [[2, 0], [4, 1], [5, 3], [3, 5], [1, 4], [0, 2]] : [[3, 0], [5, 2], [4, 4], [2, 5], [0, 3], [1, 1]];
            for (const q of ring)
                c.fillRect(x + q[0], 86 + q[1], 1, 1);
            box(c, x + 2, 88, 2, 2, "#8a6a58");
        }
    }
}
