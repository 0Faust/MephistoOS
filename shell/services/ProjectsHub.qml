pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Niri Projects & Workspaces Hub (Mod+Ctrl+S, `angelos projects`):
// visual overview of Niri workspaces, instant global window search, inline
// workspace renaming, and 1-click Niri layout save/restore via niri-session.py.
Singleton {
    id: root

    property bool open: false
    property var layouts: []
    property string statusMsg: ""
    readonly property string _script: Quickshell.shellDir + "/scripts/umbriel-layouts.py"

    function toggle() {
        if (open)
            close();
        else
            show();
    }
    function show() {
        if (Shell.locked || Shell.setupLocked)
            return;
        statusMsg = "";
        open = true;
        refreshLayouts();
    }
    function close() {
        open = false;
    }

    function refreshLayouts() {
        lister.running = false;
        lister.running = true;
    }
    function saveLayout(name) {
        const clean = String(name || "").trim();
        if (!clean)
            return;
        runner.command = ["python3", _script, "save", clean];
        runner.running = false;
        runner.running = true;
    }
    function restoreLayout(name) {
        if (!name)
            return;
        Quickshell.execDetached(["python3", _script, "restore", name]);
        close();
    }
    function deleteLayout(name) {
        if (!name)
            return;
        runner.command = ["python3", _script, "delete", name];
        runner.running = false;
        runner.running = true;
    }
    function workspaceName(output, idx) {
        const map = Config.workspaces.names || {};
        return map[output + ":" + idx] || "";
    }
    function renameWorkspace(output, idx, name) {
        const map = Object.assign({}, Config.workspaces.names || {});
        const key = output + ":" + idx;
        const clean = String(name || "").trim();
        if (clean)
            map[key] = clean;
        else
            delete map[key];
        Config.workspaces.names = map;
    }

    Process {
        id: lister
        command: ["python3", root._script, "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n").map(l => l.trim()).filter(l => l && !l.startsWith("(") && !l.startsWith("Нет"));
                root.layouts = lines.map(l => l.split(/\s+/)[0]).filter(x => x);
            }
        }
    }
    Process {
        id: runner
        stdout: StdioCollector {
            onStreamFinished: {
                root.statusMsg = text.trim();
                root.refreshLayouts();
            }
        }
    }
}
