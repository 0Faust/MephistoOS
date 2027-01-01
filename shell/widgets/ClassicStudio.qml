import QtQuick
import Quickshell
import qs.config
import qs.services
import "StudioMap.js" as StudioMap

// The Classic skin's live scene: «32-bit Студия», a room at a window on a big city. It is one
// picture of 640x360 put together by shaders/classic_studio.frag from what each light does to the
// room (art/classic-studio), so the sun, the weather, the lamp, the screens and the curtains all
// light everything in it, the cat too. Here is what the room knows: the hour (the sun's real
// height), the weather (Forecast), the music, the timer — and what its things do when they are
// clicked (press, turn), for widgets/ClassicStudioInput to call.
Item {
    id: root

    required property string screenName
    property var levels: []                  // the music's 16 bands (MusicSpectrum, from WallpaperView)
    readonly property bool ready: room.status === Image.Ready && hung && cat.status === Image.Ready && city.status === Image.Ready && sky.status === Image.Ready && ties.status === Image.Ready
    readonly property bool awake: visible && ready && !Motion.still && !Power.eco && !Shell.stillScreen(screenName) && !Shell.desktopCovered(screenName)
    readonly property bool hearsMusic: awake && Lyrics.playing
    readonly property var cfg: Config.wallpaper

    // ---- the picture on the screen: whole pixels, cut at the sides when the screen isn't 16:9 ----
    readonly property real scale_: Math.max(width / 640, height / 360)
    readonly property point origin: Qt.point((width - 640 * scale_) / 2, (height - 360 * scale_) / 2)
    function toArt(x, y) {
        return Qt.point((x - origin.x) / scale_, (y - origin.y) / scale_);
    }
    function toScreen(x, y) {
        return Qt.point(x * scale_ + origin.x, y * scale_ + origin.y);
    }

    // ---- the hour: the sun's height in degrees ----
    property var now: new Date()
    readonly property real sun: {
        const fixed = { "dawn": 5, "day": 40, "sunset": -1, "night": -30 }[cfg.classicRoomTime];
        if (fixed !== undefined)
            return fixed;
        const at = Forecast.place, rad = Math.PI / 180;
        const lat = at && isFinite(at.lat) ? at.lat : 48, lon = at && isFinite(at.lon) ? at.lon : -now.getTimezoneOffset() / 4;
        const day = Math.floor((now - new Date(now.getFullYear(), 0, 0)) / 86400000);
        const tilt = 23.44 * Math.sin(2 * Math.PI / 365 * (day - 81)) * rad;
        const turn = (now.getUTCHours() + now.getUTCMinutes() / 60 + lon / 15 - 12) * 15 * rad;
        return Math.asin(Math.max(-1, Math.min(1, Math.sin(lat * rad) * Math.sin(tilt) + Math.cos(lat * rad) * Math.cos(tilt) * Math.cos(turn)))) / rad;
    }
    // the light at a height of the sun; between two rows it is mixed. The colours are light, not
    // paint (linear, may be over 1)
    readonly property var hours: [
        { "e": -16, "sky": [.075, .1, .24], "sun": [0, 0, 0], "set": [0, 0, 0], "fill": [.052, .05, .095], "top": [.006, .009, .034], "mid": [.02, .022, .08], "low": [.075, .05, .125], "amb": [.045, .05, .115], "dir": [.012, .008, .02], "stars": 1, "win": 252, "disc": 0, "dark": 1 },
        { "e": -7, "sky": [.17, .18, .4], "sun": [0, 0, 0], "set": [.12, .05, .06], "fill": [.085, .078, .14], "top": [.02, .032, .125], "mid": [.09, .07, .22], "low": [.36, .16, .24], "amb": [.11, .11, .24], "dir": [.06, .025, .04], "stars": .55, "win": 190, "disc": 0, "dark": .8 },
        { "e": -1, "sky": [.72, .44, .52], "sun": [0, 0, 0], "set": [1.9, .95, .5], "fill": [.26, .21, .28], "top": [.1, .12, .33], "mid": [.46, .23, .36], "low": [1.15, .5, .24], "amb": [.33, .24, .36], "dir": [.55, .24, .13], "stars": 0, "win": 95, "disc": 1, "dark": .35 },
        { "e": 6, "sky": [.82, .7, .7], "sun": [.35, .28, .2], "set": [1.35, .86, .5], "fill": [.42, .38, .42], "top": [.2, .29, .54], "mid": [.58, .5, .6], "low": [1.1, .76, .52], "amb": [.48, .44, .5], "dir": [.6, .42, .25], "stars": 0, "win": 32, "disc": .8, "dark": .1 },
        { "e": 20, "sky": [.85, .95, 1.1], "sun": [1.5, 1.35, 1.1], "set": [0, 0, 0], "fill": [.55, .56, .6], "top": [.13, .33, .72], "mid": [.3, .54, .88], "low": [.66, .8, .92], "amb": [.52, .6, .72], "dir": [.62, .55, .43], "stars": 0, "win": 0, "disc": 0, "dark": 0 }
    ]
    readonly property var hour: {
        const h = hours;
        let i = 0;
        while (i < h.length - 2 && sun > h[i + 1].e)
            i++;
        const k = Math.max(0, Math.min(1, (sun - h[i].e) / (h[i + 1].e - h[i].e))), out = {};
        for (const key in h[i]) {
            const a = h[i][key], b = h[i + 1][key];
            out[key] = Array.isArray(a) ? a.map((v, n) => v + (b[n] - v) * k) : a + (b - a) * k;
        }
        return out;
    }

    // ---- the weather ----
    readonly property string weather: cfg.classicRoomWeather && cfg.classicRoomWeather !== "auto" ? cfg.classicRoomWeather : Forecast.now ? Forecast.kind(Forecast.now.code) : "partly"
    readonly property real rain: weather === "storm" ? 1 : weather === "rain" ? 0.75 : 0
    readonly property real snow: weather === "snow" ? 0.85 : 0
    readonly property real fog: weather === "fog" ? 1 : weather === "storm" ? 0.25 : rain || snow ? 0.15 : 0
    readonly property real cloud: ({ "storm": 1, "rain": 0.92, "snow": 0.85, "cloudy": 0.8, "fog": 0.75, "partly": 0.4 })[weather] || 0
    readonly property real overcast: cloud > 0.7 ? 1 : cloud * 0.35     // how much of the sun it takes
    function mixed(light, grey, k) {
        // under clouds the colours go to their own grey
        const g = (light[0] * 0.3 + light[1] * 0.5 + light[2] * 0.2) * grey, d = hour.dark;       // bluer by night
        return Qt.vector3d(light[0] + (g * (0.84 - 0.02 * d) - light[0]) * k, light[1] + (g * (0.98 - 0.2 * d) - light[1]) * k, light[2] + (g * (1.3 + 0.75 * d) - light[2]) * k);
    }
    function times(light, k) {
        return Qt.vector3d(light[0] * k, light[1] * k, light[2] * k);
    }

    // ---- lightning: now and then, two pulses; softer under «calm» ----
    property real flash: 0
    property real bolt: 0
    Timer {
        interval: 5000
        running: root.awake && root.weather === "storm"
        repeat: true
        onTriggered: {
            interval = 5000 + Math.random() * 9000;
            root.bolt = Math.random() * 0.98 + 0.01;
            strike.restart();
            if (root.curtain_ < 0.5 && Math.random() < 0.35)
                root.wake(6000);
        }
    }
    SequentialAnimation {
        id: strike
        readonly property real most: Motion.calm ? 0.25 : 0.8
        PropertyAction { target: root; property: "flash"; value: strike.most }
        PauseAnimation { duration: 70 }
        PropertyAction { target: root; property: "flash"; value: strike.most * 0.25 }
        PauseAnimation { duration: 110 }
        PropertyAction { target: root; property: "flash"; value: strike.most * 0.8 }
        NumberAnimation { target: root; property: "flash"; to: 0; duration: 520; easing.type: Easing.OutQuad }
        PropertyAction { target: root; property: "bolt"; value: 0 }
    }

    // ---- the curtains: drawn by hand and for the time of a focus ----
    readonly property bool shut: Timers.focusActive || cfg.classicRoomBlinds
    // The cloth is moved here every frame, not by an animation: a tie-back is let go (phase 0 … 0.24), then
    // the panel runs along the rod; its hem is a weight on a spring behind it and swings out at the end.
    // A frame that comes late makes the move longer, never a jump
    property real phase: 0
    property real run: 0                     // how far the panels are drawn
    property real hem: 0                     // the same for their lower edge
    property real hemSpeed: 0
    readonly property bool drawing: mover.running
    readonly property real curtain_: run
    // (also while the room is asleep to save power: a click on them is answered all the same)
    readonly property bool watched: visible && ready && !Motion.still && !Shell.desktopCovered(screenName)
    onWatchedChanged: if (!watched && mover.running) {
        mover.stop();
        settle();
    }
    onShutChanged: if (!watched) {
        mover.stop();
        settle();
    } else {
        needCloth = true;
        if (curtain.status === Image.Ready)
            mover.start();                   // else when it is there (curtain)
    }
    function settle() {
        phase = run = hem = shut ? 1 : 0;
        hemSpeed = 0;
        restFrame = shut ? 13 : 0;
    }
    // The sheet of all the frames is 32 MB, twice: here and in the GPU. It is there while the
    // curtains move (and when the pointer is on them); at rest their one frame is enough
    property int restFrame: 0
    property bool needCloth: false
    property bool hung: false                // the first frame has come
    readonly property bool wholeCloth: curtain.status === Image.Ready && (drawing || resting.status !== Image.Ready)
    Timer {
        interval: 20000
        running: root.needCloth && !root.drawing && root.hover !== "curtain"
        onTriggered: root.needCloth = false
    }
    function ease(t) {
        t = Math.max(0, Math.min(1, t));
        return t * t * t * (t * (t * 6 - 15) + 10);
    }
    FrameAnimation {
        id: mover
        onTriggered: {
            const dt = Math.min(frameTime, 0.024), to = root.shut ? 1 : 0;
            root.phase = to ? Math.min(1, root.phase + dt / 1.7) : Math.max(0, root.phase - dt / 1.7);
            root.run = root.ease((root.phase - 0.14) / 0.86);
            root.hemSpeed += ((root.run - root.hem) * 150 - root.hemSpeed * 11) * dt;
            root.hem += root.hemSpeed * dt;
            if (root.phase === to && Math.abs(root.hem - to) < 0.0015 && Math.abs(root.hemSpeed) < 0.01) {
                root.settle();
                stop();
            }
        }
    }
    onAwakeChanged: if (awake) {
        now = new Date();
        screens.all();
    }
    // the drawn frames (studio.py): 0 tied, 2 let go, … 13 drawn, each 1.14 times as wide as the one before
    readonly property real untied: ease(phase / 0.24)
    readonly property real drape: {
        if (run <= 0)
            return untied * 2;
        const grow = 1.074 / 0.25, width = 1 + (grow - 1) * run, i = Math.min(10, Math.floor(Math.log(width) / Math.log(grow) * 11 + 1e-6));
        const a = Math.pow(grow, i / 11), b = Math.pow(grow, (i + 1) / 11);
        return run >= 1 ? 13 : 2 + i + Math.max(0, Math.min(1, (width - a) / (b - a))) - (1 - untied) * 2;
    }

    // ---- the lamp (2, 1, 0; by itself it is lit when it gets dark) and the picture's light ----
    readonly property bool dark: sun < 2
    readonly property bool dusk: dark || rain > 0
    property bool begun: false
    // a lamp lit or put out by hand stays so until the next dusk or dawn
    onDarkChanged: if (begun && Config.ready && (cfg.classicRoomTime || "auto") === "auto")
        cfg.classicRoomLamp = -1
    readonly property int lamp: cfg.classicRoomLamp >= 0 ? cfg.classicRoomLamp : dusk ? 2 : 0
    property real lampLight: [0, 0.34, 1][Math.min(2, lamp)]
    Behavior on lampLight {
        NumberAnimation {
            duration: Motion.ms(240)
            easing.type: Easing.OutQuad
        }
    }
    readonly property bool neon: cfg.classicRoomNeon
    property real neonLight: neon ? 1 : 0
    property real pulse: 0                   // the bass, for the sign
    // a tube doesn't just light up: it stutters first
    onNeonChanged: if (awake) {
        if (neon)
            stutter.restart();
        else {
            stutter.stop();
            neonLight = 0;
        }
    } else
        neonLight = neon ? 1 : 0
    SequentialAnimation {
        id: stutter
        PropertyAction { target: root; property: "neonLight"; value: 0.7 }
        PauseAnimation { duration: 60 }
        PropertyAction { target: root; property: "neonLight"; value: 0.05 }
        PauseAnimation { duration: 140 }
        PropertyAction { target: root; property: "neonLight"; value: 0.9 }
        PauseAnimation { duration: 90 }
        PropertyAction { target: root; property: "neonLight"; value: 0.3 }
        PauseAnimation { duration: 90 }
        PropertyAction { target: root; property: "neonLight"; value: 1 }
    }

    // ---- the cat: sleeps; stroked (or startled) it sits up for a while ----
    property bool catUp: false
    property int catStep: 0
    property real love: 0
    property bool drowsy: false              // about to lie down again
    // 0-2 breathes in its sleep, 3 an ear twitches, 4 the head up, 5 sits, 6 its eyes shut, 7 8 the tail
    readonly property int catFrame: !catUp ? (catStep % 19 === 13 ? 3 : [0, 1, 2, 1][catStep % 4]) : catStep === 0 || drowsy ? 4 : love > 0 && love < 1 ? 6 : [5, 7, 7, 5, 8, 8, 5, 6][(catStep - 1) % 8]
    function wake(ms) {
        if (!catUp)
            catStep = 0;
        catUp = true;
        drowsy = false;
        nap.interval = ms;
        nap.restart();
    }
    Timer {
        id: nap
        onTriggered: {
            // not while someone is looking
            if (root.hover === "cat") {
                root.drowsy = false;
                restart();
            } else if (!root.drowsy) {
                root.drowsy = true;
                interval = 900;
                restart();
            } else {
                root.catUp = false;
                root.catStep = 0;
            }
        }
    }
    property real catAge: 0                  // how long it has been in this frame (step)
    onCatFrameChanged: catAge = 0
    NumberAnimation {
        id: purr
        target: root
        property: "love"
        from: 0.01
        to: 1
        duration: 1500
    }

    // ---- the screens ----
    readonly property bool screensOn: cfg.classicRoomMonitor
    readonly property alias stats: numbers
    readonly property var timer: Timers.items.length ? (Timers.items.find(i => i.kind === "pomodoro") || Timers.items[0]) : null
    readonly property bool onAir: StreamMode.onAir
    property int crtPage: timer ? 2 : Lyrics.playing ? 1 : 0
    property int pvmPage: 0
    property int clockPage: 0
    property bool blink: true
    // the big one turns to what has just begun; a click turns it anywhere
    readonly property bool timed: timer !== null
    onTimedChanged: crtPage = timed ? 2 : Lyrics.playing ? 1 : 0
    Connections {
        target: Lyrics
        function onPlayingChanged() {
            if (Lyrics.playing && !root.timed)
                root.crtPage = 1;
            screens.draw("crt pvm radio tape");
        }
        function onTrackKeyChanged() {
            screens.scroll = 0;
            screens.draw("crt radio tape");
        }
    }
    Connections {
        target: Audio
        function onVolumeChanged() {
            screens.draw("crt pvm");
        }
        function onMutedChanged() {
            screens.draw("crt pvm");
        }
        function onMicMutedChanged() {
            screens.draw("pvm air");
        }
    }
    onCrtPageChanged: screens.draw("crt", true)
    onPvmPageChanged: screens.draw("pvm", true)
    onClockPageChanged: screens.draw("clock", true)
    onOnAirChanged: screens.draw("air", true)
    onScreensOnChanged: screens.all()
    ClassicStudioStats {
        id: numbers
        on: root.awake && root.screensOn
        net: root.pvmPage === 1
        onCpuPastChanged: if (root.pvmPage === 0)
            screens.draw("pvm")
        onDownPastChanged: if (root.pvmPage === 1)
            screens.draw("pvm")
    }
    onHearsMusicChanged: if (!hearsMusic) {
        pulse = 0;
        screens.hear([]);
        screens.bars = screens.bars.map(() => 0);
        screens.draw("crt pvm");
    }
    // the music on the screens, 12 times a second
    function play_() {
        if (levels.length && !Motion.calm) {
            const b = (levels[0] + levels[1] + (levels[2] || 0)) / 3;
            pulse = b > pulse ? b : Math.max(0, pulse * 0.7);
        }
        screens.hear(levels);
        screens.scroll++;
        if (screens.scroll % 3 === 0)
            screens.reel++;
        screens.draw("radio tape" + (crtPage === 1 ? " crt" : "") + (pvmPage === 2 ? " pvm" : ""));
    }
    SystemClock {
        enabled: root.visible
        precision: SystemClock.Minutes
        onDateChanged: {
            root.now = date;
            screens.draw("clock radio");
        }
    }

    // ---- what the things do ----
    property string hover: ""                // what the pointer is over (ClassicStudioInput)
    onHoverChanged: if (hover === "curtain")
        needCloth = true
    readonly property var ids: ({ "lamp": 1, "crt": 2, "pvm": 3, "clock": 4, "radio": 5, "notes": 6, "mug": 7, "neon": 8, "photos": 9, "keys": 10, "air": 11, "tapes": 12, "curtain": 14, "cat": 15 })
    // the thing at a point of the screen, "" = nothing that answers
    function thingAt(x, y) {
        if (!ready)
            return "";
        const p = toArt(x, y), t = StudioMap.at(p.x, p.y, curtain_ > 0.5, catUp);
        if (ids[t] === undefined || (!screensOn && (t === "crt" || t === "pvm")))
            return "";
        return t;
    }
    // where over the thing its label stands, in the room's pixels
    readonly property var tips: ({ "lamp": [130, 176], "crt": [414, 168], "pvm": [552, 174], "clock": [289, 266], "radio": [50, 102], "notes": [108, 302], "mug": [218, 262], "neon": [593, 60], "keys": [380, 290], "air": [554, 174], "tapes": [207, 304], "curtain": [320, 40], "cat": [275, 234] })
    function about(t) {
        const song = Lyrics.player ? Lyrics.title : "";
        switch (t) {
        case "lamp":
            return [I18n.t("Лампа", "Lamp"), [I18n.t("зажечь", "light it"), I18n.t("погасить", "put it out"), I18n.t("приглушить", "dim it")][lamp]];
        case "crt":
            return [[I18n.t("Рабочий стол", "Desk"), I18n.t("Музыка", "Music"), I18n.t("Фокус", "Focus")][crtPage], [I18n.t("обзор столов · вкладки сверху", "overview · tabs on top"), I18n.t("играть или пауза · вкладки сверху", "play or pause · tabs on top"), timer ? I18n.t("пауза или дальше", "pause or resume") : I18n.t("начать 25 минут работы", "start 25 minutes of work")][crtPage]];
        case "pvm":
            return [[I18n.t("Система", "System"), I18n.t("Сеть", "Network"), I18n.t("Звук", "Sound")][pvmPage], I18n.t("следующая страница", "next page")];
        case "clock":
            return [I18n.t("Часы", "Clock"), I18n.t("время, дата, погода", "time, date, weather")];
        case "radio":
            return [song || I18n.t("Магнитола", "Boombox"), !Lyrics.player ? I18n.t("сначала включи музыку в плеере", "start music in a player first") : I18n.t("играть или пауза · колесо — громкость", "play or pause · wheel: volume")];
        case "tapes":
            return [I18n.t("Кассеты", "Cassettes"), Lyrics.player ? I18n.t("следующий трек", "next track") : I18n.t("сначала включи музыку в плеере", "start music in a player first")];
        case "notes":
            return [I18n.t("Блокнот", "Notebook"), I18n.t("открыть заметки", "open the notes")];
        case "mug":
            return [I18n.t("Кофе", "Coffee"), Awake.manual ? I18n.t("допить: компьютер снова сможет засыпать", "finish it: the computer may sleep again") : I18n.t("горячий: не давать компьютеру засыпать", "a hot one: keep the computer awake")];
        case "neon":
            return [I18n.t("Картина с подсветкой", "The lit picture"), neon ? I18n.t("выключить", "switch off") : I18n.t("включить", "switch on")];
        case "photos":
            return [I18n.t("Фотографии", "Photos"), I18n.t("выбрать обои", "pick a wallpaper")];
        case "keys":
            return [I18n.t("Клавиатура", "Keyboard"), I18n.t("открыть поиск", "open the search")];
        case "air":
            return [onAir ? I18n.t("В эфире", "On air") : I18n.t("Не в эфире", "Off air"), Audio.micMuted ? I18n.t("включить микрофон", "switch the microphone on") : I18n.t("выключить микрофон", "mute the microphone")];
        case "curtain":
            return [I18n.t("Шторы", "Curtains"), Timers.focusActive ? I18n.t("закрыты до конца фокуса", "drawn until the focus ends") : shut ? I18n.t("открыть", "open") : I18n.t("задёрнуть", "draw")];
        case "cat":
            return [I18n.t("Кот", "Cat"), catUp ? I18n.t("погладить", "stroke") : I18n.t("спит, можно погладить", "asleep, may be stroked")];
        }
        return ["", ""];
    }
    function press(t, x, y) {
        const p = toArt(x, y);
        if (t === "lamp")
            cfg.classicRoomLamp = (lamp + 2) % 3;
        else if (t === "crt")
            pressCrt(p.x - 361, p.y - 182);
        else if (t === "pvm")
            pvmPage = (pvmPage + 1) % 3;
        else if (t === "clock")
            clockPage = (clockPage + 1) % (Forecast.now ? 3 : 2);
        else if (t === "radio")
            play();
        else if (t === "tapes") {
            if (Lyrics.player && Lyrics.player.canGoNext)
                Lyrics.player.next();
        } else if (t === "notes")
            Shell.toggleNotes();
        else if (t === "mug")
            Awake.set("toggle");
        else if (t === "neon")
            cfg.classicRoomNeon = !neon;
        else if (t === "photos")
            WallPicker.toggle(screenName);
        else if (t === "keys")
            Shell.launcherOpen = !Shell.launcherOpen;
        else if (t === "air")
            Audio.toggleMic();
        else if (t === "curtain") {
            if (!Timers.focusActive)
                cfg.classicRoomBlinds = !cfg.classicRoomBlinds;
        } else if (t === "cat") {
            if (!Motion.still)
                purr.restart();
            wake(14000);
        }
    }
    function play() {
        if (Lyrics.player && Lyrics.player.canTogglePlaying)
            Lyrics.player.togglePlaying();
    }
    function pressCrt(x, y) {
        if (y < 14) {
            crtPage = x < 34 ? 0 : x < 70 ? 1 : 2;
            return;
        }
        if (crtPage === 0)
            Niri.toggleOverview();
        else if (crtPage === 1)
            play();
        else if (timer)
            Timers.toggle(timer.id);
        else
            Timers.startFocus(25, 5);
        screens.draw("crt");
    }
    // the wheel over a thing: the radio's volume, the screens' pages, the lamp's light
    function turns(t) {
        return t === "radio" || t === "crt" || t === "pvm" || t === "lamp";
    }
    function turn(t, step) {
        if (t === "radio")
            Audio.step(step * 0.05);
        else if (t === "crt")
            crtPage = (crtPage + (step > 0 ? 2 : 1)) % 3;
        else if (t === "pvm")
            pvmPage = (pvmPage + (step > 0 ? 2 : 1)) % 3;
        else if (t === "lamp")
            cfg.classicRoomLamp = Math.max(0, Math.min(2, lamp + step));
    }

    // ---- time: one clock for everything that moves by itself ----
    // A change costs the whole window two frames (the second only because the scene is a layer), so
    // the cat, the screens and the music wait for the next step instead of drawing frames of their
    // own. In rain and snow, and while the cat is stroked, a step is the scene's own rate
    // (Settings → Wallpaper); to music 12 a second (the notes rise 8 pixels in one), else 8
    property real time: 0
    readonly property bool lively: awake && curtain_ < 1 && (rain > 0 || snow > 0 || love > 0 && love < 1)
    property real blinkAge: 0
    property real playAge: 0
    property bool counted: false
    onLivelyChanged: count(lively)
    Component.onDestruction: count(false)
    Component.onCompleted: {
        settle();
        Forecast.wanted = true;
        begun = true;
        count(lively);
    }
    function count(on) {
        if (on === counted)
            return;
        counted = on;
        DeskClock.walls += on ? 1 : -1;
    }
    Connections {
        target: DeskClock
        enabled: root.lively
        function onTick(dt) {
            root.step(Math.min(dt, 0.1));
        }
    }
    Timer {
        interval: root.lively ? 42 : root.hearsMusic ? 83 : 125
        running: root.awake && (!root.lively || DeskClock.sceneFps <= 0)
        repeat: true
        onTriggered: root.step(interval / 1000)
    }
    function step(dt) {
        time = (time + dt) % 7200;
        catAge += dt;
        if (catAge >= [0.9, 0.9, 0.9, 0.17, 0.52, 0.56, 0.17, 0.56, 0.56][catFrame] - 0.01) {
            catAge = 0;
            catStep = catStep % 760 + 1;
        }
        // the cursor, the countdown
        blinkAge += dt;
        if (blinkAge >= 1) {
            blinkAge = 0;
            blink = !blink;
            if (screensOn && crtPage !== 1)
                screens.draw("crt");
        }
        if (hearsMusic && (playAge += dt) >= 0.08) {
            playAge = 0;
            play_();
        }
        screens.paintDue();
    }

    // ---- the picture ----
    component Sheet: Image {
        visible: false
        smooth: false
        asynchronous: true
    }
    Sheet { id: room; source: Qt.resolvedUrl("../assets/classic/studio_room.png") }
    Sheet {
        id: curtain
        source: root.needCloth ? resting.source : ""
        cache: false
        onStatusChanged: if (status === Image.Ready && root.watched && root.phase !== (root.shut ? 1 : 0))
            mover.start()
    }
    Sheet {
        id: resting
        source: Qt.resolvedUrl("../assets/classic/studio_curtains.png")
        sourceClipRect: Qt.rect(0, root.restFrame * 208, 2738, 208)
        retainWhileLoading: true
        cache: false
        onStatusChanged: if (status === Image.Ready)
            root.hung = true
    }
    Sheet { id: ties; source: Qt.resolvedUrl("../assets/classic/studio_ties.png") }
    Sheet { id: cat; source: Qt.resolvedUrl("../assets/classic/studio_cat.png") }
    Sheet { id: city; source: Qt.resolvedUrl("../assets/classic/studio_city.png") }
    Sheet { id: sky; source: Qt.resolvedUrl("../assets/classic/studio_sky.png") }
    ClassicStudioScreens {
        id: screens
        studio: root
    }
    ShaderEffectSource {
        id: glass
        sourceItem: screens
        hideSource: true
        smooth: false
        visible: false
        textureSize: Qt.size(192, 104)
    }
    Rectangle {
        anchors.fill: parent
        color: "#0d0a14"
    }
    ShaderEffect {
        id: view
        x: root.origin.x
        y: root.origin.y
        width: 640 * root.scale_
        height: 360 * root.scale_
        visible: root.ready
        blending: false
        // drawn at the art's own size, then every pixel a whole square
        layer.enabled: true
        layer.textureSize: Qt.size(640, 360)
        layer.smooth: false

        readonly property real shade: 1 - root.overcast * 0.35 - root.rain * 0.1
        // a crt's light follows its page
        readonly property var tube: [[.2, .55, .38], [.6, .24, .36], [.62, .42, .18]][root.crtPage]
        readonly property real dark: 0.3 + 0.7 * root.hour.dark

        property var roomTex: room
        property var curtTex: root.wholeCloth ? curtain : resting
        property real curtRow: root.wholeCloth ? 0 : Math.floor(curtPos)
        property real curtRows: root.wholeCloth ? 14 : 1
        property var catTex: cat
        property var cityTex: city
        property var scrTex: glass
        property var skyTex: sky
        property var tieTex: ties
        property real time: root.time
        property vector3d lSky: root.mixed(root.hour.sky, 1, root.overcast * 0.7).times(shade)
        property vector3d lSun: root.times(root.hour.sun, 1 - root.overcast * 0.94)
        property vector3d lSet: root.times(root.hour.set, 1 - root.overcast * 0.9)
        property vector3d lFill: root.mixed(root.hour.fill, 1, root.overcast * 0.6).times(shade)
        property vector3d lLamp: root.times([1, 1, 1], root.lampLight * (0.45 + 0.55 * root.hour.dark))
        property vector3d lCrt: root.times(tube, root.screensOn ? dark : 0)
        property vector3d lPvm: root.times([.45, .36, .25], root.screensOn ? dark : 0)
        property vector3d lNeon: root.times([.9, .9, .9], root.neonLight * (0.35 + 0.65 * root.hour.dark) * (1 + 0.55 * (Motion.calm ? 0 : root.pulse)))
        property vector3d lAir: root.times([1, 1, 1], root.onAir ? dark : 0)
        property vector3d lFairy: root.times([1, 1, 1], dark)
        property vector3d skyTop: root.mixed(root.hour.top, 1.5, root.overcast).times(shade)
        property vector3d skyMid: root.mixed(root.hour.mid, 1.05, root.overcast).times(shade)
        property vector3d skyLow: root.mixed(root.hour.low, 0.85 + 0.5 * root.hour.dark, root.overcast).times(shade)
        property vector3d cityAmb: root.mixed(root.hour.amb, 1 + root.hour.dark, root.overcast * 0.7).times(shade)
        property vector3d cityDir: root.times(root.hour.dir, 1 - root.overcast * 0.9)
        property real stars: root.hour.stars * (1 - root.overcast)
        property real windowsOn: Math.min(252, root.hour.win + (root.overcast > 0.9 ? 45 : 0))
        property real moon: root.hour.dark > 0.5 ? (1 - root.overcast) * Math.min(1, root.hour.stars * 1.4) : 0
        property real sunUp: root.hour.disc * (1 - root.overcast)
        property real rain: root.rain
        property real snow: root.snow
        property real fog: root.fog
        property real cloud: root.cloud
        property real flash: root.flash
        property real bolt: root.bolt
        property real curtPos: Math.max(0, root.drape)
        property real curtSway: root.drawing ? (root.hem - root.run) * 172 : 0
        // while it moves the cloth is drawn between the pixels too, and comes to rest on them
        property real curtSoft: !root.drawing ? 0 : Math.min(1, root.phase * 12, (1 - root.phase) * 12 + Math.abs(root.hem - root.run) * 60)
        property real curtShut: root.run
        property real tieFrame: Math.round(root.untied * 11)
        property real catFrame: root.catFrame
        property real love: root.love
        property real hover: root.ids[root.hover] || 0
        property real steam: Awake.manual ? 1 : 0.5
        property real notes: root.hearsMusic ? 1 : 0
        property real calm: Motion.calm ? 1 : 0
        fragmentShader: Qt.resolvedUrl("../shaders/classic_studio.frag.qsb")
    }
}
