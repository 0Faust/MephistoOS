pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Live wallpapers from the internet (the picker's «Живые» → «Мастерская Steam», «MotionBGS», «YouTube»;
// modules/wallpicker/LiveFind): scripts/live_sources.py searches and downloads. Steam downloads a
// Workshop wallpaper itself once the owner subscribes to it there; here it is only waited for.
Singleton {
    id: root

    property string source: "mine"          // mine | shows | steam | motionbgs | youtube: what the tab shows
    function isOnline(s) {
        return s === "steam" || s === "motionbgs" || s === "youtube";
    }
    readonly property string script: Quickshell.shellDir + "/scripts/live_sources.py"

    // ---- the search ----
    property string query: ""
    property string kind: ""                // "" | scene | video | web (Steam)
    property var items: []
    property var thumbs: ({})               // id -> file
    property string next: ""
    property bool engine: true              // Wallpaper Engine is in Steam here
    property bool loading: false
    property string error: ""
    property string _shown: ""              // what `items` answers
    property bool _more: false
    readonly property string _key: source + "\n" + kind + "\n" + query

    function errorText(e) {
        switch (e) {
        case "offline":
            return I18n.t("Нет связи. Проверь интернет и попробуй ещё раз.", "No connection. Check the internet and try again.");
        case "changed":
            return I18n.t("Сайт изменился, и оболочка его больше не понимает. Нужно обновление.", "The site has changed and the shell no longer understands it. It needs an update.");
        case "notool":
            return I18n.t("Для YouTube нужна программа yt-dlp. Оболочка может скачать её для себя с официальной страницы: около 3 МБ, без пароля.", "YouTube needs the yt-dlp program. The shell can download it for itself from its official page: about 3 MB, no password.");
        case "oldtool":
            return I18n.t("YouTube не отдал видео. Обычно помогает свежая yt-dlp; бывает, что само видео закрыто.", "YouTube refused. A newer yt-dlp usually helps; the video itself may be closed.");
        case "disk":
            return I18n.t("Не получилось сохранить: проверь место на диске.", "Could not save: check the disk space.");
        }
        return I18n.t("Сайт не ответил как надо. Попробуй позже.", "The site did not answer properly. Try later.");
    }
    // what is asked for now, unless it is there already
    function search(again) {
        if (!isOnline(source) || (!again && _shown === _key))
            return;
        _shown = _key;
        items = [];
        next = "";
        _run("");
    }
    function more() {
        if (next && !loading)
            _run(next);
    }
    function _run(at) {
        _more = at !== "";
        error = "";
        loading = true;
        // one search at a time: the old one's late lines must not land among the new
        finder.running = false;
        finder.command = ["python3", script, "search", source, query, source === "steam" ? kind : "", at];
        finder.running = true;
    }
    Process {
        id: finder
        onExited: if (!running)
            root.loading = false
        stdout: SplitParser {
            onRead: line => {
                let e;
                try {
                    e = JSON.parse(line);
                } catch (x) {
                    return;
                }
                if (e.event === "thumb") {
                    root._thumbs[e.id] = e.file;
                    thumbTimer.start();
                    return;
                }
                root.loading = false;
                if (e.event === "error") {
                    root.error = e.error;
                    if (!root._more)
                        root._shown = "";
                    return;
                }
                root.engine = e.engine;
                root.next = e.next;
                const known = new Set(root.items.map(i => i.id));
                root.items = root.items.concat(e.items.filter(i => !known.has(i.id)));
            }
        }
    }
    // ---- yt-dlp for YouTube, the shell's own copy ----
    readonly property bool tooling: toolRun.running
    property string toolError: ""
    property var _toolThen: null
    function getTool(then) {
        if (toolRun.running)
            return;
        toolError = "";
        _toolThen = then || null;
        toolRun.running = true;
    }
    Process {
        id: toolRun
        command: ["python3", root.script, "tool"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.toolError = JSON.parse(line).error || "";
                } catch (e) {}
            }
        }
        onExited: code => {
            if (code !== 0)
                root.toolError = root.toolError || "offline";
            else if (root._toolThen)
                root._toolThen();
        }
    }

    // pictures come one by one: shown in handfuls
    property var _thumbs: ({})
    Timer {
        id: thumbTimer
        interval: 120
        onTriggered: root.thumbs = Object.assign({}, root._thumbs)
    }

    // ---- is it on the disk: its id among the owner's own, "" when not ----
    function ownId(item) {
        const own = item ? LiveEngine.library.find(i => i.reason !== "gone" && (i.id === item.id || (item.slug && i.source === (files[item.id] || item.source)))) : null;
        return own ? own.id : "";
    }

    // ---- MotionBGS and YouTube: one download at a time ----
    property var files: ({})                // item id -> the downloaded file
    property var getting: null              // the item
    property real progress: 0
    property string getError: ""
    property string getErrorId: ""
    signal downloaded(string id)            // the id it has in the library
    function get(item, big) {
        if (getting)
            return;
        getting = item;
        progress = 0;
        getError = "";
        getter.command = ["python3", script, "get", item.id, item.slug, big ? "4k" : "hd"];
        getter.running = true;
    }
    function cancelGet() {
        getting = null;
        getter.running = false;
    }
    Process {
        id: getter
        onExited: {
            if (!root.getting)
                return;
            root.getErrorId = root.getting.id;
            root.getError = root.getError || "site";
            root.getting = null;
        }
        stdout: SplitParser {
            onRead: line => {
                let e;
                try {
                    e = JSON.parse(line);
                } catch (x) {
                    return;
                }
                const item = root.getting;
                if (!item)
                    return;
                if (e.event === "progress")
                    root.progress = e.value;
                else if (e.event === "error")
                    root.getError = e.error;
                else if (e.event === "done") {
                    root.files = Object.assign({}, root.files, {
                        [item.id]: e.source
                    });
                    root.getting = null;
                    LiveEngine.refresh();
                    if (WallPicker.open)
                        root.downloaded(e.id);
                    else
                        root.tell(item.title, e.source);
                }
            }
        }
    }

    // ---- Steam: its page opened, its download waited for ----
    property var waiting: ({})              // id -> title
    function openInSteam(item) {
        Quickshell.execDetached(["xdg-open", "steam://url/CommunityFilePage/" + item.id]);
        waiting = Object.assign({}, waiting, {
            [item.id]: item.title
        });
        _wait();
        // Steam's window would open under the picker
        WallPicker.close();
    }
    function stopWaiting(id) {
        const w = Object.assign({}, waiting);
        delete w[id];
        waiting = w;
        _wait();
    }
    function _wait() {
        waiter.running = false;
        const ids = Object.keys(waiting);
        if (!ids.length)
            return;
        waiter.command = ["python3", script, "wait"].concat(ids);
        waiter.running = true;
    }
    Process {
        id: waiter
        // half an hour without a subscription: no longer waited for
        onExited: code => {
            if (code === 0)
                root.waiting = {};
        }
        stdout: SplitParser {
            onRead: line => {
                let e;
                try {
                    e = JSON.parse(line);
                } catch (x) {
                    return;
                }
                if (e.event !== "arrived" || !root.waiting[e.id])
                    return;
                const w = Object.assign({}, root.waiting);
                delete w[e.id];
                root.waiting = w;
                LiveEngine.refresh();
                if (!WallPicker.open)
                    root.tell(e.title, e.source);
            }
        }
    }

    // ---- «downloaded», with a button to put it up ----
    property var _told: []
    function tell(title, source) {
        _told = _told.concat([[title, source]]);
        _tellNext();
    }
    function _tellNext() {
        if (teller.running || !_told.length)
            return;
        const t = _told[0];
        _told = _told.slice(1);
        teller.source = t[1];
        teller.command = ["timeout", "65", "notify-send", "-a", "MephistoOS", "-i", "preferences-desktop-wallpaper", "--wait", "-t", "60000", "-A", "put=" + I18n.t("Поставить", "Put up"), I18n.t("Живые обои скачаны", "Live wallpaper downloaded"), t[0].replace(/&/g, "&amp;").replace(/</g, "&lt;")];
        teller.running = true;
    }
    Process {
        id: teller
        property string source
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() === "put")
                WallPicker.putLive(teller.source)
        }
        onExited: Qt.callLater(root._tellNext)
    }
}
