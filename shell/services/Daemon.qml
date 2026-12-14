pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Unified background watcher daemon (scripts/mephistoos-daemon.py):
// multiplexes cam-watch, caps-watch, usb-watch, waiting, and screenshot-sort
// into a single Python process to save RAM and startup overhead.
Singleton {
    id: root

    readonly property bool wanted: Config.ready && !Shell.dev
    readonly property bool running: proc.running
    property var lastLine: ({})

    signal event(string src, string line)

    function last(src) {
        return lastLine[src] || "";
    }

    Process {
        id: proc
        running: root.wanted
        command: ["python3", "-u", Quickshell.shellDir + "/scripts/mephistoos-daemon.py", "cam", "caps", "usb", "waiting", "shots"]
        stdout: SplitParser {
            onRead: raw => {
                let msg;
                try {
                    msg = JSON.parse(raw);
                } catch (e) {
                    return;
                }
                if (!msg || typeof msg.src !== "string")
                    return;
                const line = String(msg.line || "");
                const m = Object.assign({}, root.lastLine);
                m[msg.src] = line;
                root.lastLine = m;
                root.event(msg.src, line);
            }
        }
        onExited: if (root.wanted && !restart.running)
            restart.start()
    }
    Timer {
        id: restart
        interval: 5000
        onTriggered: if (root.wanted)
            proc.running = true
    }
}
