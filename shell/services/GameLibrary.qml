pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "GameList.js" as GameList

// The game library (Mod+Shift+G, modules/gamelib): every game of Steam, Heroic, Faugus, Lutris and
// the ones added by hand. scripts/game-library.py collects them each time it opens; the gamepad is
// heard (scripts/pad-nav.py) only while it is open. Nothing is kept while it is closed but the
// settings (Config.library).
Singleton {
    id: root

    property bool open: false
    property bool away: false                // a file chooser is open over the desktop
    property string screenName: ""
    readonly property bool shown: open && !away && !Shell.locked
    readonly property var cfg: Config.library

    // ---- the list ----
    property var data: null                  // game-library.py list
    readonly property bool loading: !data
    readonly property var all: data ? GameList.order(data.games, {
        "pinned": GameList.plain(cfg.pinned, []),
        "hidden": GameList.plain(cfg.hidden, []).map(h => h.id),
        "pictures": GameList.plain(cfg.pictures, {}),
        "own": GameList.plain(cfg.own, []),
        "windows": GameList.plain(cfg.windows, {})
    }, data.frames, playedOf) : []
    property string query: ""
    readonly property var items: {
        const q = Search.norm(query);
        if (!q)
            return all;
        const vs = Search.variants(q);
        return all.filter(g => vs.some(v => Search.textScore(Search.norm(g.name), v) >= 0.6));
    }
    readonly property int ready: GameList.ready(items)       // the first ones can be played at once
    property int cursor: 0
    readonly property var current: items[cursor] || null
    property string currentId: ""
    onCurrentChanged: if (current)
        currentId = current.id
    property bool _searched: false
    property string _home: ""                // the picked game before the search
    onQueryChanged: if (query && items.length && !_searched) {
        _searched = true;
        _home = currentId;
    } else if (!query)
        _searched = false;
    onItemsChanged: {
        // the same game stays picked when the list changes under it; nothing found: the one before
        if (!items.length && _searched)
            currentId = _home;
        const i = query ? -1 : items.findIndex(g => g.id === currentId);
        cursor = i >= 0 ? i : Math.max(0, Math.min(items.length - 1, query ? 0 : cursor));
    }
    readonly property int twoWeeks: all.reduce((a, g) => a + g.twoWeeks, 0)
    readonly property var twoWeeksGame: all.reduce((a, g) => g.twoWeeks > (a ? a.twoWeeks : 0) ? g : a, null)

    // the screen-time counter's word on a window: {s, last}
    function playedOf(app) {
        const id = String(app).toLowerCase(), days = Wellbeing.days || {};
        let s = 0, last = "";
        for (const day in days)
            for (const k in days[day].apps || {})
                if (k.toLowerCase() === id) {
                    s += days[day].apps[k];
                    if (day > last)
                        last = day;
                }
        return {
            "s": s,
            "last": last ? new Date(last + "T00:00:00").getTime() / 1000 : 0
        };
    }

    function toggle() {
        open ? close() : show();
    }
    function show() {
        if (open || Shell.locked || Shell.setupLocked)
            return;
        const s = Shell.focusedScreen;
        screenName = s ? s.name : "";
        query = "";
        cursor = 0;
        currentId = "";
        launching = null;
        layer = "";
        lister.running = true;
        open = true;
    }
    function close() {
        open = false;
        away = false;
        launching = null;
        layer = "";
        drop.restart();
    }
    Timer {
        id: drop
        // the window is gone by then (GameLibraryWindow's Linger)
        interval: 20500
        onTriggered: if (!root.open) {
            root.data = null;
            root.art = ({});
        }
    }
    Process {
        id: lister
        command: ["python3", "-I", Quickshell.shellPath("scripts/game-library.py"), "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d = null;
                try {
                    d = JSON.parse(text);
                } catch (e) {}
                root.data = d && d.games ? d : root.data || {
                    "games": [],
                    "frames": {}
                };
            }
        }
    }

    // ---- the pictures Heroic has not kept: from Epic's servers, once (game-library.py art) ----
    property var art: ({})                   // url -> file, "" while asked or not to be had
    function picture(g, kind) {
        if (!g)
            return "";
        const file = g[kind] || art[g[kind + "Url"]] || "";
        return file ? "file://" + encodeURI(file).replace(/#/g, "%23").replace(/\?/g, "%3F") : "";
    }
    property var _asked: ({})
    function want(g, kind) {
        const url = g && !g[kind] ? g[kind + "Url"] : "";
        if (!url || _asked[url] || !open)
            return;
        _asked[url] = true;
        if (!fetcher.running)
            fetcher.running = true;
        fetcher.write(JSON.stringify([url, kind]) + "\n");
    }
    Process {
        id: fetcher
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellPath("scripts/game-library.py"), "art"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const r = JSON.parse(line);
                    root.art = Object.assign({}, root.art, {
                        [r.url]: r.path
                    });
                } catch (e) {}
            }
        }
    }
    onOpenChanged: if (!open) {
        fetcher.running = false;
        _asked = {};
    }

    // ---- words ----
    function time(minutes) {
        return minutes < 60 ? minutes + I18n.t(" мин", " min") : Math.floor(minutes / 60) + I18n.t(" ч", " h");
    }
    function when(seconds) {
        const d = new Date(seconds * 1000), now = new Date();
        const days = Math.round((new Date(now.getFullYear(), now.getMonth(), now.getDate()) - new Date(d.getFullYear(), d.getMonth(), d.getDate())) / 86400000);
        if (days <= 0)
            return I18n.t("сегодня", "today");
        if (days === 1)
            return I18n.t("вчера", "yesterday");
        const l = Qt.locale(I18n.english ? "en_US" : "ru_RU");
        return d.toLocaleDateString(l, days < 300 ? I18n.t("d MMMM", "MMMM d") : I18n.t("d MMM yyyy", "MMM d, yyyy"));
    }
    readonly property var stores: ({
            "steam": "Steam",
            "epic": "Epic Games",
            "gog": "GOG",
            "amazon": "Amazon",
            "heroic": "Heroic",
            "faugus": "Faugus",
            "lutris": "Lutris",
            "own": I18n.t("добавлена вручную", "added by hand")
        })
    // what is known about a game: [[value, what it is]]
    function facts(g) {
        if (!g)
            return [];
        const out = [];
        if (g.minutes)
            out.push([time(g.minutes), I18n.t("сыграно", "played")]);
        if (g.last)
            out.push([when(g.last), I18n.t("последний раз", "last time")]);
        if (g.fps) {
            out.push([String(g.fps), I18n.t("обычно кадров/с", "usual fps")]);
            out.push([String(g.low), I18n.t("просадки до", "drops to")]);
        }
        if (!g.installed || !out.length)
            out.push([stores[g.source] || g.source, I18n.t("магазин", "store")]);
        return out;
    }
    readonly property string freeFrom: [...new Set(items.slice(ready).map(g => stores[g.source]))].join(I18n.t(" и ", " and "))

    // ---- starting a game: its picture stays till its window is there ----
    property var launching: null             // the game
    property bool late: false                // two minutes went by without a window
    property var _before: []
    function play(g) {
        if (!g || launching)
            return;
        late = false;
        _before = (Niri.windows || []).map(w => w.raw_id);
        launching = g;
        if (g.installed) {
            // open already: just there
            const known = GameList.plain(cfg.windows, {})[g.id];
            const w = known ? (Niri.windows || []).find(x => GameWatch.idOf(x) === known) : null;
            if (w) {
                close();
                Niri.focusWindow(w.id);
                return;
            }
            check();
            if (!launching)
                return;
        }
        Shell.exec(g.run, g.dir || undefined, g.source === "own" ? g.id.slice(4) : undefined);
        (g.installed ? patience : leaving).restart();
    }
    function check() {
        const g = launching;
        if (!g || !g.installed)
            return;
        const w = GameList.started(Niri.windows || [], _before, g, x => GameWatch.isGame(x), x => GameWatch.idOf(x));
        if (!w)
            return;
        const id = GameWatch.idOf(w);
        if (id !== "steam_app_" + g.steamId && GameList.plain(cfg.windows, {})[g.id] !== id)
            cfg.windows = Object.assign(GameList.plain(cfg.windows, {}), {
                [g.id]: id
            });
        if (g.source === "own" && !GameWatch.choiceOf(id))
            GameWatch.choose(id, "game");
        patience.stop();
        close();
        Niri.focusWindow(w.id);
    }
    function stopWaiting() {
        patience.stop();
        launching = null;
    }
    // the store itself: where the game is when it did not start
    function openStore(g) {
        const app = {
            "steam": ["steam"],
            "faugus": ["faugus-launcher"],
            "lutris": ["lutris"]
        }[g.source] || ["heroic"];
        close();
        Shell.exec(app);
    }
    Connections {
        target: Niri
        enabled: !!root.launching
        function onWindowsChanged() {
            Qt.callLater(root.check);
        }
    }
    Connections {
        target: GameWatch
        enabled: !!root.launching
        function onOpenChanged() {
            Qt.callLater(root.check);
        }
    }
    Timer {
        id: patience
        interval: 120000
        onTriggered: root.late = true
    }
    Timer {
        id: leaving
        interval: 1600
        onTriggered: root.close()
    }

    // ---- what the menu does ----
    function isPinned(g) {
        return GameList.plain(cfg.pinned, []).includes(g.id);
    }
    function pin(g) {
        const p = GameList.plain(cfg.pinned, []);
        cfg.pinned = p.includes(g.id) ? p.filter(x => x !== g.id) : p.concat([g.id]);
    }
    function hide(g) {
        if (g.source === "own") {
            cfg.own = GameList.plain(cfg.own, []).filter(o => o.id !== g.id);
            return;
        }
        cfg.hidden = GameList.plain(cfg.hidden, []).filter(h => h.id !== g.id).concat([{
                "id": g.id,
                "name": g.name
            }]);
    }
    function unhide(id) {
        cfg.hidden = GameList.plain(cfg.hidden, []).filter(h => h.id !== id);
    }
    function setPicture(g, path) {
        const p = GameList.plain(cfg.pictures, {});
        if (path)
            p[g.id] = path;
        else
            delete p[g.id];
        cfg.pictures = p;
    }
    property string _pictureFor: ""
    function choosePicture(g) {
        if (picker.running)
            return;
        _pictureFor = g.id;
        picker.command = ["python3", Quickshell.shellPath("scripts/pick-file.py"), "--remember", "game-picture", I18n.t("Картинка для игры", "A picture for the game"), I18n.t("Картинки", "Pictures"), "*.png", "*.jpg", "*.jpeg", "*.webp"];
        away = true;
        picker.running = true;
    }
    Process {
        id: picker
        stdout: StdioCollector {
            onStreamFinished: if (text.trim())
                root.setPicture({
                    "id": root._pictureFor
                }, text.trim().split("\n")[0])
        }
        onExited: root.away = false
    }
    function openFolder(g) {
        close();
        Shell.exec(["xdg-open", g.dir]);
    }
    function openPage(g) {
        close();
        Shell.exec(["xdg-open", g.store]);
    }
    function addOwn(id, name, command, dir, icon) {
        const key = "own:" + id;
        cfg.own = GameList.plain(cfg.own, []).filter(o => o.id !== key).concat([{
                "id": key,
                "name": name,
                "command": command,
                "dir": dir || "",
                "icon": icon || ""
            }]);
        query = "";
        cursor = Math.max(0, items.findIndex(g => g.id === key));
    }
    // `proton`'s page of a Steam game, in the window itself
    function tune(g) {
        if (!g || !g.steamId || !g.installed)
            return;
        if (!GameTune.data)
            GameTune.reload();
        layer = "tune";
    }

    // ---- over the scene: "" | menu | own | tune | keys (the on-screen keyboard) ----
    property string layer: ""
    property real zoom: 1                    // the stage's scale: 1 = its own 1920×1080 pixels
    readonly property var menu: {
        const g = current;
        if (!g)
            return [];
        const out = [];
        const add = (text, run) => out.push({
                "text": text,
                "run": run
            });
        if (g.installed)
            add(isPinned(g) ? I18n.t("Открепить", "Unpin") : I18n.t("Закрепить в начале", "Pin to the front"), () => pin(g));
        if (g.steamId && g.installed)
            add(I18n.t("Параметры запуска", "Launch options"), () => tune(g));
        add(I18n.t("Сменить картинку", "Change the picture"), () => choosePicture(g));
        if (GameList.plain(cfg.pictures, {})[g.id])
            add(I18n.t("Вернуть прежнюю картинку", "Put the old picture back"), () => setPicture(g, ""));
        if (g.dir)
            add(I18n.t("Открыть папку", "Open the folder"), () => openFolder(g));
        if (g.store)
            add(I18n.t("Страница в магазине", "Store page"), () => openPage(g));
        add(g.source === "own" ? I18n.t("Убрать из Игротеки", "Take out of the library") : I18n.t("Скрыть", "Hide"), () => hide(g));
        add(I18n.t("Добавить свою игру", "Add a game of your own"), () => layer = "own");
        return out;
    }

    // ---- the gamepad ----
    property string pad: "none"              // xbox | sony | nintendo | none
    property bool byPad: false               // the last thing pressed was on it: the hints show its letters
    signal pressed(string what)
    readonly property bool homeWanted: Config.ready && cfg.homeButton && !Shell.locked && !Shell.setupLocked && !GameWatch.anyOpen
    readonly property bool padWanted: Config.ready && (open || cfg.homeButton)
    onPadWantedChanged: padWanted ? Daemon.startWorker("padnav", []) : Daemon.stopWorker("padnav")
    Component.onCompleted: if (padWanted)
        Daemon.startWorker("padnav", [])
    function tellPad() {
        Daemon.send("padnav", shown ? "on" : "off");
        Daemon.send("padnav", homeWanted && !open ? "home on" : "home off");
    }
    onShownChanged: tellPad()
    onHomeWantedChanged: tellPad()
    Connections {
        target: Daemon
        function onEvent(src, line) {
            if (src !== "padnav")
                return;
            if (line.startsWith("pad ")) {
                // its first word: it listens now (a new one after the daemon's restart too)
                root.pad = line.slice(4);
                root.tellPad();
            } else if (line === "home") {
                if (root.homeWanted) {
                    root.byPad = true;
                    root.show();
                }
            } else if (root.shown) {
                root.byPad = true;
                root.pressed(line);
            }
        }
    }
}
