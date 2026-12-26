pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// A short tap of Meta opens the Start menu, like on Windows (scripts/meta-tap.py).
// Holding Meta alone shows the shortcut sheet (services/KeySheet) until it is let go;
// using it in a shortcut does neither.
Singleton {
    id: root

    property string status: "off"      // off | starting | ready | noperm | noevdev | error
    // a dev instance next to the live one would open a second menu on every tap
    readonly property bool wanted: Config.ready && (Config.bar.metaTap || Config.bar.keySheetHold) && (!Shell.dev || Quickshell.env("MEPHISTO_DEV_TAP") === "1")

    function coversOutput(w) {
        const s = Shell.screenByName(Niri.focusedOutput);
        const l = Niri.layoutOf(w);
        const size = l ? l.window_size : null;
        return !!s && !!size && size[0] >= s.width && size[1] >= s.height;
    }
    function tap() {
        if (!Config.bar.metaTap)
            return;
        if (Shell.locked || Shell.sessionOpen || Shell.clipboardOpen || Idle.active)
            return;
        if (Shell.launcherOpen) {
            Shell.launcherOpen = false;
            return;
        }
        // Desktop 10's search (typed into from Start, or its own): the key closes it, as it
        // closes Start — not Start again
        if (Shell.searchScreen !== "") {
            Shell.closeSearch();
            return;
        }
        if (Shell.startScreen === "" && !Config.bar.metaTapFullscreen && coversOutput(Niri.focusedWindow))
            return;   // games and fullscreen video keep the keyboard
        Shell.toggleStart("");
    }

    readonly property bool useDaemon: Daemon.wanted
    function syncWorker() {
        if (!useDaemon)
            return;
        if (root.wanted) {
            root.status = "starting";
            Daemon.startWorker("metatap", ["--max-ms", String(Config.bar.metaTapMs)]);
        } else {
            Daemon.stopWorker("metatap");
            root.status = "off";
        }
    }
    onWantedChanged: syncWorker()
    onUseDaemonChanged: syncWorker()
    Component.onCompleted: syncWorker()

    Connections {
        target: Daemon
        enabled: root.useDaemon
        function onEvent(src, line) {
            if (src !== "metatap")
                return;
            if (line === "tap")
                root.tap();
            else if (line === "down")
                KeySheet.holdStart();
            else if (line === "spoil" || line === "up")
                KeySheet.holdEnd();
            else if (["ready", "noperm", "noevdev"].includes(line))
                root.status = line;
        }
        function onWorkerState(src, state) {
            if (src !== "metatap")
                return;
            if (state === "stopped" && (root.status === "starting" || root.status === "ready"))
                root.status = root.wanted ? "error" : "off";
        }
    }

    Process {
        id: daemon
        running: root.wanted && !root.useDaemon
        command: ["python3", "-u", Quickshell.shellDir + "/scripts/meta-tap.py", "--max-ms", String(Config.bar.metaTapMs)]
        onRunningChanged: {
            if (running)
                root.status = "starting";
            else if (root.status === "starting" || root.status === "ready")
                root.status = root.wanted ? "error" : "off";
        }
        stdout: SplitParser {
            onRead: line => {
                if (line === "tap")
                    root.tap();
                else if (line === "down")
                    KeySheet.holdStart();
                else if (line === "spoil" || line === "up")
                    KeySheet.holdEnd();
                else if (["ready", "noperm", "noevdev"].includes(line))
                    root.status = line;
            }
        }
        stderr: StdioCollector {}
        onExited: if (root.wanted && !root.useDaemon && root.status !== "noperm" && root.status !== "noevdev")
            restart.start()
    }
    Timer {
        id: restart
        interval: 5000
        onTriggered: if (root.wanted && !root.useDaemon)
            daemon.running = true
    }
    // new threshold: restart the worker/daemon with it
    Connections {
        target: Config.bar
        function onMetaTapMsChanged() {
            if (root.useDaemon) {
                root.syncWorker();
            } else if (daemon.running) {
                daemon.running = false;
                restart.interval = 300;
                restart.start();
            }
        }
    }
}
