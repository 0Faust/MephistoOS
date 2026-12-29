pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Zero-overhead text snippets for Launcher (type `;key` to paste, `;add key text` to save).
// Persisted in ~/.config/mephistoos/snippets.json; 0% idle CPU.
Singleton {
    id: root

    property int revision: 0
    property string _rawJson: ""

    readonly property string filePath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/mephistoos/snippets.json"

    FileView {
        id: storeFile
        path: root.filePath
        printErrors: false
        onLoaded: {
            root._rawJson = text() || "";
            root.revision++;
        }
    }

    function _defaults() {
        return ({
            "shrug": "¯\\_(ツ)_/¯",
            "date": "{DATE}",
            "time": "{TIME}"
        });
    }

    function _store() {
        if (!_rawJson)
            return _defaults();
        let obj = null;
        if (_rawJson.trim().startsWith("{")) {
            obj = JSON.parse(_rawJson);
        }
        return (obj && typeof obj === "object") ? obj : _defaults();
    }

    function _persist(obj) {
        const serialized = JSON.stringify(obj, null, 2) + "\n";
        _rawJson = serialized;
        revision++;
        Quickshell.execDetached(["python3", "-c",
            "import os, pathlib, sys; p = pathlib.Path(sys.argv[1]); p.parent.mkdir(parents=True, exist_ok=True); tmp = p.with_suffix('.tmp'); tmp.write_text(sys.argv[2], encoding='utf-8'); os.replace(tmp, p)",
            filePath, serialized]);
    }

    function expand(raw) {
        const now = new Date();
        return String(raw || "")
            .replace(/\{DATE\}/g, Qt.formatDate(now, "yyyy-MM-dd"))
            .replace(/\{TIME\}/g, Qt.formatTime(now, "hh:mm"));
    }

    function entries() {
        const s = _store();
        return Object.keys(s).sort().map(k => ({
            "key": k,
            "raw": String(s[k]),
            "text": expand(s[k])
        }));
    }

    function add(key, text) {
        const k = String(key || "").trim().toLowerCase().replace(/^;/, "");
        const v = String(text || "").trim();
        if (!k || !v)
            return false;
        const st = _store();
        st[k] = v;
        _persist(st);
        return true;
    }

    function remove(key) {
        const k = String(key || "").trim().toLowerCase().replace(/^;/, "");
        const st = _store();
        if (!(k in st))
            return false;
        delete st[k];
        _persist(st);
        return true;
    }

    function copyAndPaste(text) {
        const val = expand(text);
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy && sleep 0.12 && command -v wtype >/dev/null 2>&1 && wtype -- \"$1\" || true", "--", val]);
    }
}
