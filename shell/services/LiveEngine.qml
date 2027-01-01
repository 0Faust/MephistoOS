pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Live wallpapers (the picker's «Живые», Settings → Wallpaper → Live wallpapers): Steam Workshop
// scenes, videos, web pages. One that is put up is kept as the path of its still
// (~/.local/share/mephistoos/live/<id>/still.png, scripts/live_library.py), so everything that
// keeps, restores and recolours a picture works for it, and the still shows whenever the engine
// does not. scripts/live-engine.py runs the engine; it draws on the Background layer, under the
// shell's own wallpaper window (modules/background/Background: on Bottom while `mode`), which
// goes see-through once the engine is ready on that screen (WallpaperView.engineLive).
Singleton {
    id: root

    readonly property string dir: Config.home + "/.local/share/mephistoos/live/"
    readonly property var cfg: Config.wallpaper
    function isLive(path) {
        const p = Wallpapers.origin(path || "");
        return p.startsWith(dir) && p.endsWith("/still.png");
    }

    // ---- what is wanted ----
    readonly property var kept: {
        const w = Wallpapers.heavenWall;
        return [LiveShow.wall, w.fallback].concat(Object.values(w.outputs || {}), Object.values(w.workspaces || {})).map(p => Config.expand(p || "")).filter(p => isLive(p));
    }
    // a live wallpaper is put up somewhere: the shell's wallpaper window stands on Bottom
    readonly property bool mode: Config.ready && kept.length > 0
    // the live ones on the screens now: output -> still (none in hell, in the Classic room, without motion)
    readonly property var showing: {
        const m = {};
        if (!mode || Wallpapers.hellOn || Wallpapers.classicRoomActive || Motion.still)
            return m;
        for (const s of Quickshell.screens) {
            const ws = Niri.activeWorkspace(s.name);
            const p = Wallpapers.origin(Wallpapers.resolve(s.name, ws ? ws.idx : 1));
            if (isLive(p))
                m[s.name] = p;
        }
        return m;
    }
    property var _last: ({})
    // a desk with an ordinary picture covers the engine: it waits there, paused, for the way back
    onShowingChanged: if (Object.keys(showing).length)
        _last = Object.assign({}, _last, showing)
    function pausedOn(output) {
        return cfg.enginePaused || !showing[output] || Shell.stillScreen(output) || !StreamMode.effectsOn(output);
    }
    readonly property var wish: {
        const walls = {}, outs = Quickshell.screens.map(s => s.name);
        if (mode && !blocked && !Motion.still)
            for (const o of outs) {
                const p = showing[o] || (kept.includes(_last[o]) ? _last[o] : "");
                if (p)
                    walls[o] = {
                        "still": p,
                        "paused": pausedOn(o)
                    };
            }
        return {
            "outputs": outs,
            "walls": walls,
            "fps": cfg.engineFps,
            "volume": cfg.engineVolume,
            "muted": cfg.engineMuted,
            "highPerf": cfg.engineHighPerf,
            "pauseMaximized": cfg.enginePauseMaximized,
            "pauseBattery": cfg.enginePauseBattery,
            "viz": cfg.engineViz,
            "backdrop": cfg.engineBackdrop,
            "retry": _retry
        };
    }
    readonly property bool needed: Object.keys(wish.walls).length > 0
    property int _retry: 0

    // ---- what it says ----
    property var ready: ({})            // output -> the still whose engine draws there
    property var errors: ({})           // output -> {still, error}
    function playing(path) {
        return Object.values(ready).includes(Wallpapers.origin(path || ""));
    }
    function errorOf(path) {
        const p = Wallpapers.origin(path || "");
        const e = Object.values(errors).find(e => e.still === p);
        return e ? e.error : "";
    }
    // the engine's words, in plain ones
    function errorText(error) {
        switch (error) {
        case "gone":
            return I18n.t("Этих обоев больше нет на диске: возможно, ты отписался от них в Steam.", "This wallpaper is no longer on the disk: maybe you unsubscribed from it in Steam.");
        case "noengine":
            return I18n.t("Не найден движок живых обоев Frame Rust.", "The live wallpaper engine, Frame Rust, was not found.");
        case "timeout":
            return I18n.t("Обои не запустились за 20 секунд.", "The wallpaper did not start within 20 seconds.");
        case "base":
            return I18n.t("Это настройка к другим обоям, а их нет. Подпишись на основные обои в Steam.", "This is a preset of another wallpaper that is missing. Subscribe to the main one in Steam.");
        case "still":
            return I18n.t("Не получилось сделать кадр этих обоев: возможно, они не поддерживаются.", "No picture could be made of this wallpaper: it may not be supported.");
        case "trash":
            return I18n.t("Не получилось удалить: файл не перенёсся в корзину.", "It could not be deleted: the file did not go to the trash.");
        case "disk":
            return I18n.t("Не получилось сохранить обои: проверь место на диске.", "The wallpaper could not be saved: check the disk space.");
        }
        if (error.includes("gtk-layer-shell"))
            return I18n.t("Веб-обоям нужна библиотека gtk-layer-shell. Установи её командой: sudo pacman -S gtk-layer-shell", "Web wallpapers need the gtk-layer-shell library. Install it: sudo pacman -S gtk-layer-shell");
        return I18n.t("Движок не смог показать эти обои.", "The engine could not show this wallpaper.") + (error ? "\n" + error : "");
    }
    function retry() {
        errors = {};
        _retry++;
    }
    function _event(e) {
        const r = Object.assign({}, ready), er = Object.assign({}, errors);
        for (const o of e.outputs || []) {
            // what an engine on its way out says must not touch the one that took its place
            if (e.event === "ready")
                r[o] = e.still;
            else if (r[o] === e.still)
                delete r[o];
            if (e.event === "failed")
                er[o] = {
                    "still": e.still,
                    "error": e.error
                };
            else if (e.event === "ready")
                delete er[o];
        }
        ready = r;
        errors = er;
    }

    // ---- the engine's keeper ----
    // a moment late on purpose: the wallpaper window goes to its layer and shows the still first
    readonly property string wishKey: JSON.stringify(wish)
    onWishKeyChanged: if (!sendTimer.running)
        sendTimer.start()
    Timer {
        id: sendTimer
        interval: 120
        onTriggered: {
            if (engine.running)
                engine.write(root.wishKey + "\n");
            else if (root.needed)
                engine.running = true;
        }
    }
    Process {
        id: engine
        command: ["python3", Quickshell.shellDir + "/scripts/live-engine.py"]
        stdinEnabled: true
        onStarted: write(root.wishKey + "\n")
        onExited: {
            root.ready = {};
            if (root.needed)
                again.start();
        }
        stdout: SplitParser {
            onRead: line => {
                try {
                    root._event(JSON.parse(line));
                } catch (e) {
                    console.warn("live engine:", line);
                }
            }
        }
    }
    Timer {
        id: again
        interval: 3000
        onTriggered: if (root.needed)
            engine.running = true
    }

    // ---- the separate Frame Rust app: never two engines at once ----
    property var foreign: null          // {running, autostart}; null: not asked yet
    readonly property bool blocked: !foreign || foreign.running
    property var _afterRelease: null
    function checkForeign() {
        if (!foreignRun.running)
            foreignRun.exec(["python3", script, "foreign"]);
    }
    // the owner agreed: out of the login start, and quit
    function release(then) {
        _afterRelease = then || null;
        foreignRun.exec(["python3", script, "release"]);
    }
    onModeChanged: if (mode)
        checkForeign()
    Process {
        id: foreignRun
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.foreign = JSON.parse(text);
                } catch (e) {
                    return;
                }
                if (root.foreign.running && root._afterRelease)
                    return foreignAgain.start();        // it is still closing
                const then = root._afterRelease;
                root._afterRelease = null;
                if (then)
                    then();
            }
        }
    }
    Timer {
        id: foreignAgain
        interval: 500
        onTriggered: root.checkForeign()
    }

    // ---- the library (the picker's tab) ----
    readonly property string script: Quickshell.shellDir + "/scripts/live_library.py"
    property var library: []
    property bool engineFound: true
    property bool loaded: false
    readonly property bool loading: lister.running
    function refresh() {
        checkForeign();
        if (!lister.running)
            lister.running = true;
    }
    function itemOf(path) {
        const p = Wallpapers.origin(path || "");
        return library.find(i => i.still === p) || null;
    }
    Process {
        id: lister
        command: ["python3", root.script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    for (const i of d.items)
                        if (i.id === "music")
                            i.title = I18n.t("Сейчас играет", "Now playing");
                    root.library = d.items;
                    root.engineFound = d.engine;
                } catch (e) {}
                root.loaded = true;
                const names = {};
                for (const i of root.library)
                    if (i.still)
                        names[i.still] = i.title;
                Wallpapers.liveNames = names;
            }
        }
    }

    // the still of a wallpaper made for this screen, then then(item, error)
    property string preparing: ""       // the source at work
    property var _then: null
    function prepare(source, output, then) {
        if (preparer.running)
            return;
        preparing = source;
        _then = then;
        preparer.exec(["python3", script, "prepare", source, "--size", Wallpapers.screenPixels(output)]);
    }
    Process {
        id: preparer
        stdout: StdioCollector {
            onStreamFinished: {
                let d = null;
                try {
                    d = JSON.parse(text);
                } catch (e) {}
                root.preparing = "";
                const then = root._then;
                root._then = null;
                if (then)
                    then(d && d.still ? d : null, d ? d.error || "" : "still");
                root.refresh();
            }
        }
    }
    // a still that is gone (a cleaned folder) made again from its live.json or the Workshop; once
    property var _remade: ({})
    signal remade(string still)
    function remake(still, output) {
        if (_remade[still] || remaker.running)
            return;
        _remade[still] = true;
        remaker.still = still;
        remaker.exec(["python3", script, "remake", still, "--size", Wallpapers.screenPixels(output)]);
    }
    Process {
        id: remaker
        property string still
        onExited: code => {
            if (code !== 0)
                return;
            root.remade(still);
            root.retry();
        }
    }
    // ---- taking one out ----
    // what removing it means: "trash" (downloaded: its file goes to the trash), "list" (an own video
    // or one already gone: only the list forgets it), "steam" (Steam deletes its own, once
    // unsubscribed), "" (comes with Wallpaper Engine)
    function removal(item) {
        if (!item)
            return "";
        if (item.reason === "gone" || item.origin === "file")
            return "list";
        return item.origin === "download" ? "trash" : item.origin === "workshop" ? "steam" : "";
    }
    readonly property bool removing: remover.running
    function remove(item, then) {
        if (remover.running)
            return;
        remover.item = item;
        remover.then = then || null;
        remover.exec(["python3", script, "remove", item.id]);
    }
    Process {
        id: remover
        property var item: null
        property var then: null
        onExited: code => {
            if (code === 0 && item.still)
                WallPicker.forget([item.still]);
            if (then)
                then(code === 0 ? "" : "trash");
            root.refresh();
        }
    }
    // Steam's page is open: once the files are gone, the list forgets the wallpaper by itself
    property var _leaving: []
    property int _leaveChecks: 0
    function unsubscribe(item) {
        Quickshell.execDetached(["xdg-open", "steam://url/CommunityFilePage/" + item.id]);
        _leaving = _leaving.filter(id => id !== item.id).concat([item.id]);
        _leaveChecks = 60;
        // Steam's window would open under the picker
        WallPicker.close();
    }
    Timer {
        interval: 5000
        repeat: true
        running: root._leaving.length > 0
        onTriggered: {
            if (--root._leaveChecks < 0)
                root._leaving = [];
            else
                root.refresh();
        }
    }
    onLibraryChanged: {
        if (!_leaving.length || remover.running)
            return;
        const left = _leaving.map(id => library.find(i => i.id === id)).filter(i => i && i.reason !== "gone");
        const gone = library.find(i => _leaving.includes(i.id) && i.reason === "gone");
        _leaving = left.map(i => i.id).concat(gone ? [gone.id] : []);
        if (gone)
            remove(gone);
    }
    // a video of one's own: then(path), "" when none was picked
    function addVideo(then) {
        if (videoPick.running)
            return;
        _videoThen = then;
        videoPick.running = true;
    }
    property var _videoThen: null
    Process {
        id: videoPick
        command: ["python3", Quickshell.shellDir + "/scripts/pick-file.py", "--remember", "live-video", I18n.t("Видео для обоев", "Video for the wallpaper"), I18n.t("Видео", "Video"), "*.mp4", "*.webm", "*.mkv", "*.mov", "*.avi", "*.m4v"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split("\n")[0];
                const then = root._videoThen;
                root._videoThen = null;
                if (then)
                    then(f || "");
            }
        }
    }
}
