pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Zero-overhead local Reminders & Calendar events (~/.config/mephistoos/reminders.json).
// Checks once per minute (0% idle CPU) and fires desktop notifications at exact scheduled time.
Singleton {
    id: root

    property int revision: 0
    property string _rawJson: "[]"

    readonly property string filePath: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/mephistoos/reminders.json"

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root._checkDue()
    }

    FileView {
        id: storeFile
        path: root.filePath
        printErrors: false
        onLoaded: {
            root._rawJson = text() || "[]";
            root.revision++;
        }
    }

    function _list() {
        let arr = null;
        if (_rawJson && _rawJson.trim().startsWith("["))
            arr = JSON.parse(_rawJson);
        return Array.isArray(arr) ? arr : [];
    }

    function _persist(arr) {
        const serialized = JSON.stringify(arr, null, 2) + "\n";
        _rawJson = serialized;
        revision++;
        Quickshell.execDetached(["python3", "-c",
            "import os, pathlib, sys; p = pathlib.Path(sys.argv[1]); p.parent.mkdir(parents=True, exist_ok=True); tmp = p.with_suffix('.tmp'); tmp.write_text(sys.argv[2], encoding='utf-8'); os.replace(tmp, p)",
            filePath, serialized]);
    }

    // «сегодня, 18:00»: how the tiles and the lock say when
    function dayText(ms, now) {
        const d = new Date(ms);
        const days = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - new Date(now.getFullYear(), now.getMonth(), now.getDate())) / 864e5);
        const day = days === 0 ? I18n.t("сегодня", "today") : days === 1 ? I18n.t("завтра", "tomorrow") : I18n.locale.toString(d, days < 7 ? "dddd" : I18n.english ? "MMMM d" : "d MMMM");
        return day + ", " + I18n.time(d, false);
    }

    // the days of `month` that have something: {2: ["18:00 Прогулка"]}
    function inMonth(month) {
        const out = {};
        for (const e of upcoming()) {
            const d = new Date(e.at);
            if (d.getMonth() === month.getMonth() && d.getFullYear() === month.getFullYear())
                out[d.getDate()] = (out[d.getDate()] || []).concat(I18n.time(d, false) + " " + e.text);
        }
        return out;
    }

    function upcoming() {
        const now = Date.now();
        return _list().filter(it => it && !it.done && it.at >= now - 60000).sort((a, b) => a.at - b.at);
    }

    function formatAt(ms) {
        const d = new Date(ms);
        return Qt.formatDateTime(d, "dd.MM hh:mm");
    }

    function add(whenMs, text) {
        const t = String(text || "").trim();
        if (!t || !isFinite(whenMs))
            return false;
        const arr = _list();
        arr.push({
            "id": String(Date.now()) + "-" + Math.floor(Math.random() * 1000),
            "at": Math.round(whenMs),
            "text": t,
            "done": false
        });
        _persist(arr);
        Quickshell.execDetached(["notify-send", "-a", "MephistoOS", I18n.t("Напоминание добавлено", "Reminder scheduled"), formatAt(whenMs) + " · " + t]);
        return true;
    }

    function remove(id) {
        const arr = _list().filter(it => it && it.id !== id);
        _persist(arr);
    }

    // Parse "18:30 Позвонить" or "20m Проверить билд" or "2h Сон"
    function parseAndAdd(spec) {
        const s = String(spec || "").trim();
        if (!s)
            return false;
        const rel = s.match(/^(\d+)\s*(m|мин|h|ч)\s+(.+)$/i);
        if (rel) {
            const n = parseInt(rel[1], 10);
            const mult = /^(h|ч)$/i.test(rel[2]) ? 3600000 : 60000;
            return add(Date.now() + n * mult, rel[3]);
        }
        const hm = s.match(/^(\d{1,2}):(\d{2})\s+(.+)$/);
        if (hm) {
            const now = new Date();
            const target = new Date(now.getFullYear(), now.getMonth(), now.getDate(), parseInt(hm[1], 10), parseInt(hm[2], 10), 0, 0);
            if (target.getTime() <= now.getTime())
                target.setDate(target.getDate() + 1);
            return add(target.getTime(), hm[3]);
        }
        return false;
    }

    function _checkDue() {
        const now = Date.now();
        const arr = _list();
        let changed = false;
        for (let i = 0; i < arr.length; i++) {
            const it = arr[i];
            if (it && !it.done && it.at <= now) {
                it.done = true;
                changed = true;
                Quickshell.execDetached(["notify-send", "-u", "normal", "-a", "MephistoOS", I18n.t("Напоминание", "Reminder"), it.text]);
            }
        }
        if (changed)
            _persist(arr.filter(it => !it.done));
    }
}
