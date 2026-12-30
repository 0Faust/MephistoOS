pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Zero-overhead on-demand ripgrep content search for Launcher (`grep <query>`).
// Runs `rg` only when user explicitly queries `grep ...`; 0% idle CPU.
Singleton {
    id: root

    property int revision: 0
    property string lastQuery: ""
    property bool busy: false
    property string _resultsJson: "[]"
    readonly property var results: JSON.parse(_resultsJson)
    readonly property string homeDir: Quickshell.env("HOME") || ""

    property string _pendingQuery: ""

    Timer {
        id: debounce
        interval: 220
        repeat: false
        onTriggered: root._run(root._pendingQuery)
    }

    Process {
        id: rgProc
        property string buf: ""
        property string activeQuery: ""
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => {
                if (rgProc.buf.length < 32768)
                    rgProc.buf += line + "\n";
            }
        }
        onExited: (code, status) => {
            root.busy = false;
            const lines = rgProc.buf.split("\n").filter(l => l.length > 0);
            const parsed = [];
            for (let i = 0; i < lines.length && parsed.length < 40; i++) {
                const m = lines[i].match(/^([^:]+):(\d+):(.*)$/);
                if (!m)
                    continue;
                const fullPath = m[1];
                const rel = root.homeDir && fullPath.startsWith(root.homeDir + "/") ? "~/" + fullPath.slice(root.homeDir.length + 1) : fullPath;
                parsed.push({
                    "path": fullPath,
                    "rel": rel,
                    "line": parseInt(m[2], 10) || 1,
                    "text": m[3].trim().slice(0, 96)
                });
            }
            root.lastQuery = rgProc.activeQuery;
            root._resultsJson = JSON.stringify(parsed);
            root.revision++;
            if (root._pendingQuery && root._pendingQuery !== rgProc.activeQuery)
                debounce.restart();
        }
    }

    function _run(q) {
        if (!q || q.length < 2) {
            lastQuery = q;
            _resultsJson = "[]";
            busy = false;
            revision++;
            return;
        }
        if (rgProc.running)
            return;
        rgProc.buf = "";
        rgProc.activeQuery = q;
        busy = true;
        rgProc.command = [
            "rg", "--no-heading", "--line-number", "--smart-case",
            "--max-count", "3", "--max-filesize", "512K",
            "--glob", "!.git", "--glob", "!node_modules", "--glob", "!.cache",
            "--glob", "!.local/share/Trash", "--glob", "!*.lock",
            "--", q, homeDir
        ];
        rgProc.running = true;
    }

    function ask(queryText) {
        const q = String(queryText || "").trim();
        if (q === _pendingQuery && (q === lastQuery || busy || debounce.running))
            return;
        _pendingQuery = q;
        if (q.length < 2) {
            debounce.stop();
            lastQuery = q;
            _resultsJson = "[]";
            busy = false;
            revision++;
            return;
        }
        debounce.restart();
    }

    function openMatch(item) {
        if (!item || !item.path)
            return;
        // Prefer code/editor at exact line if installed, else xdg-open
        Quickshell.execDetached([
            "sh", "-c",
            "if command -v code >/dev/null 2>&1; then code -g \"$1:$2\"; elif command -v codium >/dev/null 2>&1; then codium -g \"$1:$2\"; else xdg-open \"$1\"; fi",
            "--", item.path, String(item.line || 1)
        ]);
    }

    function copyRef(item) {
        if (!item || !item.path)
            return;
        const ref = item.path + ":" + String(item.line || 1);
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "--", ref]);
    }
}
