pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "../config/Panes.js" as Panes

// Mosaic's desktop widgets are stained glass (modules/desktop/mosaic): the colours of their panes.
// Three colours out of the wallpaper (scripts/wallpaper-color.py --panes), its liveliest spot first,
// whatever accent or scheme the rest of the theme has: widgets lie on the wallpaper. Read once per
// picture and kept in ~/.cache/mephistoos/wallpaper-panes.json.
Singleton {
    id: root

    readonly property bool wanted: Theme.mosaic && Config.ready && DesktopWidgets.widgets.length > 0
    readonly property string wallpaper: wanted ? PaletteGenerator.wallpaper : ""
    readonly property string still: wallpaper ? Wallpapers.still(wallpaper, new Date()) : ""
    readonly property bool calm: Config.desktop.widgetTone === "calm"
    property var tones: []
    readonly property var colours: Panes.colours(tones, Theme.dark, calm, !Theme.glass)
    // a new wallpaper: the panes flow into its colours (not at the shell's start)
    property bool flows: false

    function of(tone) {
        return colours[tone] || colours.glass;
    }
    function fill(tone, end) {
        const c = of(tone);
        return Qt.alpha(end ? c.end : c.top, c.alpha);
    }

    // ---- the pointer over a widget: the seams near it light up (the host's input copy says where) ----
    property string spotUid: ""
    property point spot: Qt.point(0, 0)

    // ---- reading the wallpaper ----
    property var cache: ({})
    property bool cacheRead: false
    property string reading: ""
    onStillChanged: settle.restart()
    onCacheReadChanged: look()
    Timer {
        id: settle
        interval: 250
        onTriggered: root.look()
    }
    function look() {
        if (!still || !cacheRead)
            return;
        const known = cache[still];
        if (Array.isArray(known) && known.length === 3)
            return take(known);
        if (!reader.running) {
            reading = still;
            reader.running = true;
        }
    }
    function take(list) {
        if (String(list) === String(tones))
            return;
        if (tones.length) {
            flows = true;
            flow.restart();
        }
        tones = list;
    }
    Timer {
        id: flow
        interval: 1000
        onTriggered: root.flows = false
    }
    Process {
        id: reader
        command: ["python3", Quickshell.shellDir + "/scripts/wallpaper-color.py", root.reading, "--panes"]
        stdout: StdioCollector {
            onStreamFinished: {
                let list = [];
                try {
                    list = JSON.parse(text).panes.filter(c => /^#[0-9a-f]{6}$/i.test(c));
                } catch (e) {}
                if (list.length !== 3)
                    return;
                // the last forty pictures are enough
                const all = ({});
                for (const k of Object.keys(root.cache).filter(k => k !== root.reading).slice(-39))
                    all[k] = root.cache[k];
                all[root.reading] = list;
                root.cache = all;
                store.write(JSON.stringify(root.cache));
            }
        }
        // the one read, or the one that came meanwhile (a picture that can't be read isn't asked twice)
        onExited: if (root.cache[root.still] || root.still !== root.reading)
            root.look()
    }
    AsyncFile {
        id: store
        path: Config.cacheDir + "/wallpaper-panes.json"
        printErrors: false
        onLoaded: {
            try {
                root.cache = JSON.parse(text()) || {};
            } catch (e) {}
            root.cacheRead = true;
        }
        onLoadFailed: root.cacheRead = true
    }
}
