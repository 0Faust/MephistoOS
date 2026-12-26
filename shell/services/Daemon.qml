pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Unified background watcher daemon (scripts/mephistoos-daemon.py):
// multiplexes cam-watch, caps-watch, usb-watch, waiting, screenshot-sort,
// meta-tap, gesture-watch, focus-boost, peripherals, and gamma into a single
// Python process to save ~120+ MB RAM and startup overhead.
Singleton {
    id: root

    readonly property bool wanted: Config.ready && !Shell.dev
    readonly property bool running: proc.running
    property var lastLine: ({})
    property string _workersJson: "{}"

    signal event(string src, string line)
    signal workerState(string src, string state)

    function last(src) {
        return lastLine[src] || "";
    }

    function _write(obj) {
        if (!proc.running)
            return false;
        proc.write(JSON.stringify(obj) + "\n");
        return true;
    }

    function startWorker(name, args) {
        const a = Array.isArray(args) ? args : [];
        const w = JSON.parse(_workersJson);
        w[name] = a;
        _workersJson = JSON.stringify(w);
        _write({ "cmd": "start", "worker": name, "args": a });
    }

    function stopWorker(name) {
        const w = JSON.parse(_workersJson);
        if (w[name] === undefined)
            return;
        delete w[name];
        _workersJson = JSON.stringify(w);
        _write({ "cmd": "stop", "worker": name });
    }

    function send(worker, line) {
        return _write({ "dst": worker, "line": String(line) });
    }

    Process {
        id: proc
        stdinEnabled: true
        running: root.wanted
        command: ["python3", "-u", Quickshell.shellDir + "/scripts/mephistoos-daemon.py", "cam", "caps", "usb", "waiting", "shots", "focusboost"]
        onStarted: {
            const w = JSON.parse(root._workersJson);
            for (const name of Object.keys(w))
                root._write({ "cmd": "start", "worker": name, "args": w[name] });
        }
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
                if (typeof msg.state === "string") {
                    root.workerState(msg.src, msg.state);
                    return;
                }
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
