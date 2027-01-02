pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// What takes the room on the disks, by kinds of files, for Mosaic's disks widget (M, L). Counted by
// scripts/disk-kinds.py once a day, at the lowest priority, only on mains and not during a game; a
// count broken off goes on from there. Kept in ~/.cache/mephistoos/disk-kinds.json.
Singleton {
    id: root

    readonly property bool wanted: Theme.mosaic && Config.ready && DesktopWidgets.widgets.some(w => w.type === "disks" && DesktopWidgets.sizeOf(w) !== "s")
    property var disks: ({})                 // {source: {games: bytes, …}}
    property double at: 0                    // when it was counted (ms), 0 = never
    property bool known: false               // the last answer has been looked for
    property bool asked: false               // «Посчитать сейчас»: on battery too
    readonly property bool counting: count.running
    readonly property bool may: wanted && !GameWatch.active && (Power.plugged || asked)
    readonly property int dayMs: 24 * 3600 * 1000

    function of(source) {
        const kinds = disks[source] || {};
        return Object.keys(kinds).map(id => ({
                    "id": id,
                    "size": Number(kinds[id]) || 0
                }));
    }
    function label(id) {
        return ({
                "games": I18n.t("Игры", "Games"),
                "system": I18n.t("Система", "System"),
                "video": I18n.t("Видео", "Video"),
                "photo": I18n.t("Картинки", "Pictures"),
                "music": I18n.t("Музыка", "Music"),
                "docs": I18n.t("Документы", "Documents"),
                "rest": I18n.t("Остальное", "Other"),
                "used": I18n.t("Занято", "Used"),
                "free": I18n.t("Свободно", "Free")
            })[id] || id;
    }
    function now() {
        asked = true;
        if (may)
            count.running = true;
    }
    onMayChanged: if (!may)
        count.running = false

    Timer {
        running: root.may && root.known && !root.counting
        // a minute after the widget comes; then a look every ten
        interval: 60000
        repeat: true
        onTriggered: {
            interval = 600000;
            if (root.asked || Date.now() - root.at > root.dayMs)
                count.running = true;
        }
    }
    Process {
        id: count
        command: ["ionice", "-c3", "nice", "-n19", "python3", Quickshell.shellDir + "/scripts/disk-kinds.py"]
        onExited: code => {
            if (code === 0) {
                root.asked = false;
                store.reloadSoon();
            } else if (code !== 3) {
                // it can't count here: not again until tomorrow
                root.asked = false;
                root.at = Date.now();
            }
        }
    }
    AsyncFile {
        id: store
        path: root.wanted ? Config.cacheDir + "/disk-kinds.json" : ""
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.disks = d.disks || {};
                root.at = (Number(d.at) || 0) * 1000;
            } catch (e) {}
            root.known = true;
        }
        onLoadFailed: if (root.wanted)
            root.known = true
    }
}
