pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "GameRules.js" as GameRules

// Which window is a game and whether it is in front of the user now. The rules are
// GameRules.js; scripts/mephisto-game-mode.py only applies what is decided here (the power
// profile, the video card, the scheduler, the animations) and answers with Shell.gaming.
// In front = the active window of a desk on a screen, the session not locked. The mode comes on
// at once and goes 10 s after the game is left (an Alt+Tab and back doesn't switch everything
// twice), 5 s after it is closed.
Singleton {
    id: root

    // app id -> "game" | "not": the user's own word (Settings → System, the game panel)
    readonly property var choices: Config.gaming.apps || {}
    function choiceOf(appId) {
        return choices[String(appId || "").toLowerCase()] || "";
    }
    function choose(appId, what) {
        const key = String(appId || "").toLowerCase();
        if (!key)
            return;
        const next = Object.assign({}, choices);
        if (what === "game" || what === "not")
            next[key] = what;
        else
            delete next[key];
        Config.gaming.apps = next;
    }

    // a window's name for the rules: some native games give no app id, only a title
    function idOf(w) {
        return w ? String(w.app_id || w.title || "") : "";
    }
    function verdict(w, origin) {
        const s = Shell.screenByName(w.output);
        const size = (Niri.layoutOf(w) || {}).window_size;
        return GameRules.verdict(idOf(w), {
            "choice": choiceOf(idOf(w)),
            "origin": origin,
            "title": w.title,
            "big": w.is_fullscreen || w.is_maximized || !!s && !!size && size[0] >= s.width && size[1] >= s.height
        });
    }
    function isGame(w) {
        return !!w && verdict(w, origins[w.raw_id] || "");
    }

    // ---- what is open, what is in front ----
    readonly property var open: (Niri.windows || []).filter(w => isGame(w))
    function frontOn(name) {
        return !Shell.locked && !Shell.isDesktopPeek(name) && isGame(Shell.frontWindow(name));
    }
    // a game in front or any window over the whole screen: what comes out at the screen's edges
    // stays away from it
    function gameOrFullOn(name) {
        return Shell.fullscreenOn(name) || frontOn(name);
    }
    readonly property bool front: Shell.screens.some(s => frontOn(s.name))
    // the mode itself, with its delay
    property bool active: false
    readonly property bool anyOpen: open.length > 0
    property var since: ({})                 // raw window id -> ms, when the game was first seen
    onOpenChanged: {
        const ids = open.map(w => w.raw_id);
        if (ids.length === Object.keys(since).length && ids.every(i => since[i]))
            return;
        const next = {};
        for (const i of ids)
            next[i] = since[i] || Date.now();
        since = next;
    }
    onFrontChanged: {
        if (front) {
            leave.stop();
            active = true;
        } else if (active) {
            leave.restart();
        }
    }
    onAnyOpenChanged: if (!anyOpen && leave.running)
        leave.restart()
    Timer {
        id: leave
        interval: root.anyOpen ? 10000 : 5000
        onTriggered: root.active = false
    }

    // ---- to the script ----
    readonly property bool ready: Config.ready && Niri.ready
    readonly property string payload: {
        if (!Config.gaming.autoMode || !active && !anyOpen)
            return "";
        return JSON.stringify({
            "front": active,
            "battery": Power.discharging,
            "apps": [...new Set(open.map(w => w.app_id).filter(a => !!a))].sort()
        });
    }
    onPayloadChanged: later()
    // the first time too: a game that closed while the shell was away left its boost on
    onReadyChanged: later()
    Component.onCompleted: later()
    function later() {
        if (ready)
            Qt.callLater(apply);
    }
    property bool again: false
    function apply() {
        // never stopped half-way: it may be writing the compositor's settings
        if (sync.running) {
            again = true;
            return;
        }
        again = false;
        sync.command = ["sh", "-c", 'd="${XDG_RUNTIME_DIR:-/tmp}/mephistoos"; mkdir -p "$d"; if [ -n "$1" ]; then printf %s "$1" > "$d/game.new" && mv "$d/game.new" "$d/game"; else rm -f "$d/game"; fi; exec python3 "$2" >/dev/null 2>&1', "sh", payload, Quickshell.shellDir + "/scripts/mephisto-game-mode.py"];
        sync.running = true;
    }
    Process {
        id: sync
        onExited: if (root.again)
            root.apply()
    }

    // ---- who started a window: asked once, and only where the answer would matter ----
    property var origins: ({})               // raw window id -> "steam" | "heroic" | "faugus" | "lutris" | ""
    Connections {
        target: Niri
        function onWindowsChanged() {
            Qt.callLater(root.ask);
        }
    }
    function ask() {
        if (!ready || asker.running)
            return;
        const live = {};
        for (const w of Niri.windows)
            if (origins[w.raw_id] !== undefined)
                live[w.raw_id] = origins[w.raw_id];
        if (Object.keys(live).length !== Object.keys(origins).length)
            origins = live;
        const w = Niri.windows.find(x => x.pid > 1 && live[x.raw_id] === undefined && !verdict(x, "") && verdict(x, "steam"));
        if (!w)
            return;
        asker.wid = w.raw_id;
        asker.command = ["timeout", "5", "python3", "-I", Quickshell.shellDir + "/scripts/mephisto-game-mode.py", "--origin", JSON.stringify({
                "id": w.raw_id,
                "pid": w.pid,
                "app_id": w.app_id,
                "title": w.title
            })];
        asker.running = true;
    }
    Process {
        id: asker
        property string wid: ""
        stdout: StdioCollector {
            id: answer
        }
        onExited: {
            const next = Object.assign({}, root.origins);
            next[wid] = answer.text.trim();
            root.origins = next;
            Qt.callLater(root.ask);
        }
    }
}
