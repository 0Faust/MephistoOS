pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Mosaic's desktop widgets take the wallpaper's own colours for their thin things (the graphs' lines,
// the bars, the icons): three of them (scripts/wallpaper-color.py --panes), whatever accent the rest of
// the theme has, for a widget lies on the wallpaper. Read once per picture and kept in
// ~/.cache/mephistoos/wallpaper-panes.json.
Singleton {
    id: root

    readonly property bool wanted: Theme.mosaic && Config.ready && DesktopWidgets.widgets.length > 0
    readonly property string wallpaper: wanted ? PaletteGenerator.wallpaper : ""
    readonly property string still: wallpaper ? Wallpapers.still(wallpaper, new Date()) : ""
    property var tones: []
    readonly property color a: ink(0, Theme.accent)
    readonly property color b: ink(1, Theme.accent2)
    readonly property color c: ink(2, Theme.accent4)
    // light enough to be seen on the dark glass, deep enough on the light one
    function ink(i, other) {
        if (!tones[i])
            return other;
        const t = Qt.color(tones[i]);
        return Qt.hsla(Math.max(0, t.hslHue), t.hslSaturation, Theme.dark ? 0.64 : 0.42, 1);
    }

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
        tones = list;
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
