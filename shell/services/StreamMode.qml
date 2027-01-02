pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Stream mode: while OBS streams (obs-websocket, scripts/obs-watch.py) or when
// switched on by hand, MephistoOS keeps out of the picture: its sounds stay quiet, Do not disturb is on, and sparkles and
// the loading screen skip the streamed screens.
// Settings → Y2K → Stream mode; `angelos stream on|off|auto`.
Singleton {
    id: root

    property bool obsUp: false
    property bool obsLive: false
    property bool obsAuth: false             // OBS asks for a password we do not have
    // switched off by hand while OBS is live: stays off until this stream ends — also
    // through a shell restart in the middle of it (Config.stream.suppressed)
    readonly property bool suppressed: !!Config.stream.suppressed
    function unsuppress() {
        if (Config.stream.suppressed)
            Config.stream.suppressed = false;
    }
    // OBS answered but isn't streaming: the stream that was switched off is over
    Timer {
        id: notLive
        interval: 6000
        onTriggered: if (!root.obsLive)
            root.unsuppress()
    }
    readonly property bool active: Config.ready && (Config.stream.manual || (Config.stream.auto && obsLive && !suppressed))
    // OBS streams or records — whatever the mode above says. Privacy and «stay awake» go by
    // this: with the mode off (the owner's since 06.10) a stream showed private messages and
    // the idle screen and the lock came on it (16.10)
    readonly property bool onAir: obsLive || obsRec
    readonly property var screens: Config.stream.screens || []

    // is this screen seen by the viewers right now?
    function onStream(name) {
        return active && (screens.length === 0 || screens.includes(name));
    }
    // effects (sparkles, loading screen, rays, cracks) on this screen
    function effectsOn(name) {
        return !(Config.stream.effects && onStream(name));
    }
    readonly property bool quiet: active && Config.stream.mute

    function set(mode) {
        if (mode !== "toggle")
            unsuppress();
        if (mode === "on")
            Config.stream.manual = true;
        else if (mode === "off") {
            Config.stream.manual = false;
            Config.stream.auto = false;
        } else if (mode === "auto") {
            Config.stream.manual = false;
            Config.stream.auto = true;
        } else if (mode === "toggle") {
            const on = !active;
            Config.stream.manual = on;
            Config.stream.suppressed = !on && obsLive;
        }
    }

    // Do not disturb for the stream; only undone when stream mode turned it on
    onActiveChanged: sync()
    Connections {
        target: Config
        function onReadyChanged() {
            root.sync();
        }
    }
    function sync() {
        if (!Config.ready)
            return;
        if (active && Config.stream.dnd && !Config.notifications.dnd) {
            Config.notifications.dnd = true;
            Config.stream.dndSet = true;
        } else if (!active && Config.stream.dndSet) {
            Config.stream.dndSet = false;
            Config.notifications.dnd = false;
        }
    }

    property bool obsRec: false
    property real recSince: 0
    onObsLiveChanged: if (!obsLive)
        unsuppress()
    onObsRecChanged: recSince = obsRec ? Date.now() : 0

    // Settings → Streaming → OBS: connect again (a new port, OBS just started)
    function reconnect() {
        watch.running = false;
        rewatch.restart();
    }
    Timer {
        id: rewatch
        interval: 300
        onTriggered: watch.running = Qt.binding(() => root.watchWanted)
    }
    // OBS is a window on niri: nobody can be streaming while it is not running. Without
    // one, the watcher and its python (21 MB, plus journalctl) are not started at all —
    // a minute of keep covers OBS restarting (`reconnect` re-binds the same condition).
    readonly property bool obsWindow: (Niri.windows || []).some(w => /obsproject|obs-studio/i.test(String(w.app_id || "")))
    onObsWindowChanged: if (obsWindow)
        obsKeep.restart()
    Timer {
        id: obsKeep
        interval: 60000
    }
    readonly property bool watchWanted: Config.ready && (Config.stream.auto || Config.stream.manual) && (obsWindow || obsUp || obsKeep.running)
    Process {
        id: watch
        // while any stream feature wants OBS knowledge (auto switch, manual mode,
        // the streamer angel); with all of them off nothing needs the watcher
        // (perf: issue #168 #5), and with no OBS running nothing is there to answer
        running: root.watchWanted
        command: ["python3", "-u", Quickshell.shellDir + "/scripts/obs-watch.py", "--port", String(Config.stream.port || 4455)]
        stdout: SplitParser {
            onRead: line => {
                if (line === "up") {
                    root.obsUp = true;
                    root.obsAuth = false;
                    notLive.restart();
                } else if (line === "down") {
                    root.obsUp = false;
                    root.obsLive = false;
                    root.obsRec = false;
                    root.unsuppress();
                } else if (line === "live") {
                    notLive.stop();
                    root.obsLive = true;
                } else if (line === "off") {
                    root.obsLive = false;
                    root.unsuppress();
                } else if (line === "rec") {
                    root.obsRec = true;
                } else if (line === "recoff") {
                    root.obsRec = false;
                }
                else if (line === "auth")
                    root.obsAuth = true;
            }
        }
        onRunningChanged: if (!running) {
            root.obsUp = false;
            root.obsLive = false;
            root.obsRec = false;
        }
    }
}
