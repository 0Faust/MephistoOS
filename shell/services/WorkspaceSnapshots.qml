pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Zero-overhead Workspace Snapshots: save & restore open windows across Umbriel workspaces.
// Persisted in ~/.config/mephistoos/snapshots.json; 0% idle CPU.
Singleton {
    id: root

    property int revision: 0
    property string _rawJson: "{}"
    property string _pendingRestore: ""

    readonly property string filePath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/mephistoos/snapshots.json"

    Timer {
        id: settleTimer
        interval: 2200
        repeat: false
        onTriggered: {
            if (!root._pendingRestore)
                return;
            const snap = root.get(root._pendingRestore);
            root._pendingRestore = "";
            if (snap && Array.isArray(snap.windows))
                root._placeExisting(snap.windows);
        }
    }

    FileView {
        id: storeFile
        path: root.filePath
        printErrors: false
        onLoaded: {
            root._rawJson = text() || "{}";
            root.revision++;
        }
    }

    function _store() {
        let obj = null;
        if (_rawJson && _rawJson.trim().startsWith("{")) {
            obj = JSON.parse(_rawJson);
        }
        return (obj && typeof obj === "object") ? obj : ({});
    }

    function _persist(obj) {
        const serialized = JSON.stringify(obj, null, 2) + "\n";
        _rawJson = serialized;
        revision++;
        Quickshell.execDetached(["python3", "-c",
            "import os, pathlib, sys; p = pathlib.Path(sys.argv[1]); p.parent.mkdir(parents=True, exist_ok=True); tmp = p.with_suffix('.tmp'); tmp.write_text(sys.argv[2], encoding='utf-8'); os.replace(tmp, p)",
            filePath, serialized]);
    }

    function names() {
        return Object.keys(_store()).sort();
    }

    function get(name) {
        const s = _store();
        return s[name] || null;
    }

    function save(name) {
        const key = String(name || "").trim();
        if (!key)
            return false;
        const wsMap = {};
        const wss = Niri.workspaces || [];
        for (let i = 0; i < wss.length; i++)
            wsMap[wss[i].id] = wss[i].idx || (i + 1);

        const entries = [];
        const wins = Niri.windows || [];
        for (let i = 0; i < wins.length; i++) {
            const w = wins[i];
            if (!w || !w.app_id)
                continue;
            entries.push({
                "app_id": String(w.app_id),
                "ws": wsMap[w.workspace_id] || 1,
                "title": String(w.title || "").slice(0, 60)
            });
        }
        const st = _store();
        st[key] = {
            "savedAt": Date.now(),
            "windows": entries
        };
        _persist(st);
        Quickshell.execDetached(["notify-send", "-a", "MephistoOS", I18n.t("Снимок сохранён", "Snapshot saved"), key + " (" + entries.length + ")"]);
        return true;
    }

    function remove(name) {
        const st = _store();
        if (!st[name])
            return false;
        delete st[name];
        _persist(st);
        return true;
    }

    function _launchApp(appId) {
        const low = String(appId || "").toLowerCase();
        const entries = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        for (let i = 0; i < entries.length; i++) {
            const e = entries[i];
            if (!e)
                continue;
            const id = String(e.id || "").toLowerCase();
            const wm = String(e.windowClass || "").toLowerCase();
            if (id === low || id === low + ".desktop" || wm === low || id.endsWith("." + low)) {
                e.execute();
                return;
            }
        }
        Quickshell.execDetached([appId]);
    }

    function _placeExisting(entries) {
        const usedIds = {};
        const wins = Niri.windows || [];
        const missing = [];
        for (let i = 0; i < entries.length; i++) {
            const target = entries[i];
            const wantApp = String(target.app_id || "").toLowerCase();
            let found = null;
            for (let j = 0; j < wins.length; j++) {
                const w = wins[j];
                if (!w || usedIds[w.id])
                    continue;
                if (String(w.app_id || "").toLowerCase() === wantApp) {
                    found = w;
                    break;
                }
            }
            if (found) {
                usedIds[found.id] = true;
                Niri.moveWindowToWorkspaceSilent(found.id, target.ws || 1);
            } else {
                missing.push(target);
            }
        }
        return missing;
    }

    function restore(name) {
        const snap = get(name);
        if (!snap || !Array.isArray(snap.windows) || snap.windows.length === 0)
            return false;
        const missing = _placeExisting(snap.windows);
        for (let i = 0; i < missing.length; i++)
            _launchApp(missing[i].app_id);
        if (missing.length > 0) {
            _pendingRestore = name;
            settleTimer.restart();
        }
        Quickshell.execDetached(["notify-send", "-a", "MephistoOS", I18n.t("Снимок восстановлен", "Snapshot restored"), name]);
        return true;
    }
}
