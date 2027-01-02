pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "GameRules.js" as GameRules

// The game panel (Mod+G, modules/gametune/GamePanelWindow): the frames, the temperatures, the
// two volumes, a screenshot, a recording. Everything here is measured only while it is open.
Singleton {
    id: root

    property bool open: false
    property int windowId: -1                // the window it was opened for
    property string screenName: ""
    readonly property var win: windowId >= 0 ? (Niri.windows || []).find(w => w.id === windowId) || null : null
    readonly property string appId: GameWatch.idOf(win)
    readonly property bool game: !!win && GameWatch.isGame(win)
    readonly property string title: win ? String(win.title || appId) : ""
    readonly property double since: win && GameWatch.since[win.raw_id] || 0

    function toggle() {
        if (open) {
            open = false;
            return;
        }
        if (Shell.locked || Shell.setupLocked)
            return;
        const s = Shell.focusedScreen;
        const w = s ? Shell.frontWindow(s.name) : null;
        screenName = s ? s.name : "";
        windowId = w ? w.id : -1;
        open = true;
        if (steamId && !GameTune.data)
            GameTune.reload();
    }
    function close() {
        open = false;
    }

    // ---- the numbers ----
    property var stats: ({})
    Process {
        id: meter
        running: root.open
        stdinEnabled: true
        command: ["python3", "-I", Quickshell.shellDir + "/scripts/game-stats.py"].concat(root.game ? [JSON.stringify({
                "id": root.win.raw_id,
                "pid": root.win.pid,
                "app_id": root.win.app_id,
                "title": root.win.title
            })] : [])
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.stats = JSON.parse(line);
                } catch (e) {}
            }
        }
        onRunningChanged: if (!running)
            root.stats = ({})
    }

    // ---- the frames: MangoHud inside the game, turned on for one game at a time ----
    readonly property string steamId: (/^steam_app_(\d+)$/.exec(appId) || [])[1] || ""
    readonly property var tuned: steamId ? GameTune.game(steamId) : null
    readonly property var antiCheat: tuned && tuned.anticheat && tuned.anticheat.anticheats || []
    readonly property bool framesReady: !!tuned && !!tuned.now && /mephistoos\/frames\/(hidden|shown)\.conf/.test(String(tuned.now.options || ""))
    readonly property string framesLine: "MANGOHUD=1 MANGOHUD_CONFIGFILE=" + (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/mephistoos/frames/hidden.conf"
    function turnFramesOn() {
        if (steamId)
            GameTune.run(["frames", steamId]);
        else
            Quickshell.execDetached(["wl-copy", "--", framesLine]);
    }

    // ---- the two volumes ----
    readonly property var streams: open ? Audio.appStreams.map(n => {
        const p = n.properties || {};
        return {
            "node": n,
            "app": String(p["application.name"] || ""),
            "binary": String(p["application.process.binary"] || ""),
            "role": String(p["media.role"] || ""),
            "pid": Number(p["application.process.id"] || 0)
        };
    }) : []
    readonly property var voice: GameRules.voiceStreams(streams).map(s => s.node)
    readonly property var sound: game ? GameRules.gameStreams(streams, stats.pids || [], appId).map(s => s.node) : []
    function volumeOf(nodes) {
        return nodes.length && nodes[0].audio ? nodes[0].audio.volume : 0;
    }
    function setVolume(nodes, v) {
        for (const n of nodes)
            if (n.audio)
                n.audio.volume = Math.max(0, Math.min(1, v));
    }

    // ---- the buttons ----
    function shot() {
        close();
        shotLater.restart();
    }
    // once the panel has gone from the picture
    Timer {
        id: shotLater
        interval: 350
        onTriggered: Capture.shotWhole()
    }
    function record() {
        if (Capture.recording) {
            Capture.stopRecord();
            return;
        }
        const s = Shell.screenByName(screenName);
        close();
        if (s)
            Capture.recordScreen(s);
    }
    function quiet() {
        Config.notifications.dnd = !Config.notifications.dnd;
    }
    function choose() {
        GameWatch.choose(appId, game ? "not" : "game");
    }
}
