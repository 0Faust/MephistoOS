pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "CursorNames.js" as CursorNames

// Cursor theme: one theme everywhere (niri, GTK, Qt, X11/XWayland, Steam, Flatpak).
// scripts/cursors.py downloads/builds the themes and writes every config.
// One theme of the shell, one set of its own (`bySkin`), or the same everywhere if picked by hand.
Singleton {
    id: root

    // the set drawn for the shell's theme (assets/cursors), changing with it: unless one was picked by hand
    readonly property string skin: Config.relicSkin ? "relic" : Config.mephistoSkin ? "mephisto" : Config.serpSkin ? "serp" : Config.mosaicSkin ? "mosaic" : "classic"
    readonly property bool darkTone: Config.cursor.tone === "dark" || (Config.cursor.tone !== "light" && Theme.dark)
    function ownSet(which) {
        return skinSets.find(e => e.skin === which) || null;
    }
    readonly property var skinEntry: ownSet(skin)
    // a set of ours picked for every theme: in today's tone too
    readonly property string pinned: (catalog.find(e => e.theme === Config.cursor.theme) || {}).skin || ""
    readonly property bool bySkin: Config.ready && Config.cursor.bySkin && Config.cursor.bySkinSettled && !!skinEntry
    readonly property string pick: ((bySkin ? skinEntry : pinned ? ownSet(pinned) : null) || Config.cursor).theme
    readonly property string theme: (isGone(pick) ? "" : pick) || Quickshell.env("XCURSOR_THEME") || ""
    readonly property int size: pick ? Config.cursor.size : (parseInt(Quickshell.env("XCURSOR_SIZE")) || 24)
    // a set of ours from before, under a name this shell no longer makes: whoever still has one on
    // gets the one picked (wanted)
    function isGone(name) {
        return CursorNames.isGone(name, catalog.map(e => e.theme), _ourNames);
    }
    property var _ourNames: ({})
    FileView {
        path: Quickshell.shellDir + "/data/old-names.json"
        blockLoading: true
        onLoaded: root._ourNames = JSON.parse(text()).names
    }
    onThemeChanged: if (pick && _listed) {
        _attempt = "";
        Qt.callLater(sync);
    }
    property var catalog: []
    // the catalog speaks English (scripts/cursors.py); a custom set keeps its own words
    readonly property var aboutRu: ({
            "skin-classic": "слоновая кость и коричневый, латунь в кольце ожидания",
            "skin-relic": "золото, рубин в кольце ожидания",
            "skin-mephisto": "пепел и угли",
            "skin-serp": "мягкий, в цвет обоев",
            "skin-mosaic": "простой и плоский, в цвет обоев",
            "mephistoos": "пиксельные курсоры в цветах MephistoOS",
            "glitter": "MephistoOS Pixel с мерцающими блёстками",
            "mephisto": "кованое железо и угли, 8 бит",
            "pixel-amethyst": "сиреневый 8-битный набор",
            "pixel-golden": "тёплый ретро-набор",
            "pink-hearts": "розовые курсоры с сердечками",
            "modern-xp": "курсоры Windows XP, точь-в-точь, крупные размеры есть",
            "macos": "чёрная стрелка и руки, как в macOS, крупные размеры есть",
            "windows": "белая стрелка и руки, как в Windows, крупные размеры есть",
            "pixel-linux": "чёрно-белый пиксельный набор с черепом"
        })
    readonly property var loose: catalog.filter(c => !c.skin)
    readonly property var skinSets: catalog.filter(c => !!c.skin && c.tone === (darkTone ? "dark" : "light"))
    property var other: []              // cursor themes found on the system
    property var status: ({})           // where which theme is set
    property string log: ""
    property string working: ""         // id / theme being installed or applied
    readonly property bool busy: worker.running
    readonly property string script: Quickshell.shellDir + "/scripts/cursors.py"

    function refresh() {
        if (!lister.running)
            lister.running = true;
    }
    function colors() {
        return ["--accent", Theme.hex(Theme.accent), "--edge", Theme.hex(Theme.edge), "--light", "#fff4fb"];
    }
    function entryOf(themeName) {
        return catalog.find(c => c.theme === themeName) || null;
    }
    function install(id, thenApply) {
        if (worker.running)
            return;
        working = id;
        log = "";
        worker.after = thenApply ? id : "";
        worker.command = ["python3", script, "install", id].concat(colors());
        worker.running = true;
    }
    // your pick (Settings → Cursor)
    function apply(themeName, sz) {
        if (worker.running)
            return;
        Config.cursor.bySkin = false;
        Config.cursor.bySkinSettled = true;
        Config.cursor.theme = themeName;
        Config.cursor.size = sz;
        if (Shell.dev) {
            log = I18n.t("В dev-режиме системные настройки курсора не меняются", "Dev mode does not change the system cursor");
            return;
        }
        put(themeName, sz);
    }
    // Settings → Cursor → "its own for every theme"
    function setBySkin(on) {
        if (!on && !Config.cursor.theme)
            Config.cursor.theme = theme;
        Config.cursor.bySkinSettled = true;
        Config.cursor.bySkin = on;
        _attempt = "";
        Qt.callLater(sync);
    }
    // the same cursor, another size
    function resize(sz) {
        Config.cursor.size = sz;
        if (pick)
            put(theme, sz);
    }
    // a set of ours as it should be: built from today's pictures, in today's colour
    readonly property string accentHex: Theme.hex(Theme.accent).toLowerCase()
    function fresh(e) {
        return !e || !e.skin || (!!e.installed && !e.stale && (!e.tint || e.accent === accentHex));
    }
    // the wallpaper's colour settles first: it is on its way for a while
    onAccentHexChanged: if ((bySkin || pinned) && (entryOf(theme) || {}).tint)
        recolorSoon.restart()
    Timer {
        id: recolorSoon
        interval: 2500
        onTriggered: {
            root._attempt = "";
            root.sync();
        }
    }
    // the theme on the system, without touching your pick
    function put(themeName, sz) {
        if (worker.running || Shell.dev || !themeName)
            return;
        working = themeName;
        worker.after = "";
        worker.command = ["python3", script, "apply", themeName, String(sz)].concat(Config.cursor.flatpak ? [] : ["--no-flatpak"]);
        worker.running = true;
    }
    // MephistoOS Pixel follows the accent: rebuild, then make niri reload the files
    function recolor() {
        install("mephistoos", true);
    }

    // What should be on the system now. Runs after every listing, so it only ever acts on fresh status.
    property bool _listed: false
    property bool _landed: false        // the settings file's own values are in (migrateSoon)
    property string _attempt: ""        // what sync last tried: never the same twice in a row
    // a beat after Config is ready: the file's values land just after `ready`
    Timer {
        id: migrateSoon
        interval: 400
        onTriggered: {
            if (!Config.ready)
                return;
            root._landed = true;
            Qt.callLater(root.sync);
        }
    }
    Component.onCompleted: if (Config.ready)
        migrateSoon.restart()
    Connections {
        target: Config
        function onReadyChanged() {
            Qt.callLater(root.sync);
            if (Config.ready)
                migrateSoon.restart();
        }
    }
    function wanted() {
        const sz = Config.cursor.size || 24;
        const now = status.niri ? status.niri[0] : "";
        if (bySkin || pinned)
            return {
                "theme": theme,
                "size": sz
            };
        // (a Glitter without its sparkle was Pixel for a while)
        if (!isGone(now) && !(now === "MephistoOS-Pixel" && theme === "MephistoOS-Glitter"))
            return null;
        if (pick && !isGone(pick))
            return {
                "theme": theme,
                "size": sz
            };
        return null;
    }
    function sync() {
        if (!_listed || !_landed || !Config.ready || Shell.dev || worker.running)
            return;
        const now = status.niri || [];
        if (!Config.cursor.bySkinSettled)
            settle(now);
        const w = wanted();
        if (!w)
            return;
        const e = entryOf(w.theme), ready = fresh(e);
        if (ready && now[0] === w.theme && now[1] === w.size)
            return;
        const key = w.theme + "@" + w.size + (e && e.tint ? accentHex : "");
        if (_attempt === key)
            return;
        _attempt = key;
        if (e && (!e.installed || !ready))
            install(e.id, true);
        else
            put(w.theme, w.size);
    }
    // the first start with the themes' own sets: whoever had chosen some other cursor keeps it
    function settle(now) {
        const had = Config.cursor.theme || now[0] || "";
        const e = entryOf(had);
        if (had && had !== "Mephisto-Pixel" && !(e && e.skin))
            Config.cursor.bySkin = false;
        else if (!Config.cursor.theme && now[1])
            Config.cursor.size = now[1];
        Config.cursor.bySkinSettled = true;
    }

    Process {
        id: lister
        running: true
        command: ["python3", root.script, "list", "--accent", root.accentHex]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (r.error)
                        return;
                    root.catalog = r.catalog;
                    root.other = r.other;
                    root.status = r.status || {};
                    root._listed = true;
                    Qt.callLater(root.sync);
                } catch (e) {}
            }
        }
    }
    // X11's own default cursor (Steam's top strip, Wine) from the start: Xwayland begins with
    // none of the theme's (an apply sets it again on every switch; scripts/cursors.py x11_root)
    Process {
        running: !Shell.dev
        command: ["python3", root.script, "x11"]
    }
    Process {
        id: worker
        property string after: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let r = {};
                try {
                    r = JSON.parse(text);
                } catch (e) {
                    root.log = text.trim().slice(-300);
                }
                if (r.error)
                    root.log = I18n.t("Ошибка: ", "Error: ") + r.error;
                else if (r.done)
                    root.log = I18n.t("Готово: ", "Applied: ") + r.done.join(", ") + I18n.t(". Steam и открытые X11-программы подхватят курсор после перезапуска.", ". Steam and running X11 apps pick it up after a restart.");
                else if (r.theme && worker.after) {
                    // freshly built: apply it (a size nudge makes niri reload the same theme name)
                    const t = r.theme, sz = Config.cursor.size || 24;
                    if ((root.bySkin || root.pinned) && (root.entryOf(t) || {}).skin) {
                        // the shell's theme may have changed while it was built; a name that is not
                        // on yet needs no nudge
                        if (t !== root.theme)
                            return;
                        if ((root.status.niri || [])[0] !== t) {
                            Qt.callLater(() => root.put(t, sz));
                            return;
                        }
                    }
                    // the set that should be on now: put on, never made the pick
                    const ours = (t === root.theme && t !== Config.cursor.theme);
                    Qt.callLater(() => {
                        if (Shell.dev)
                            return;
                        if (ours || (Config.cursor.theme === t)) {
                            worker.command = ["python3", root.script, "apply", t, String(sz + 1)];
                            worker.after = "";
                            worker.nudgeBack = sz;
                            worker.nudgeTheme = t;
                            worker.running = true;
                        } else {
                            root.apply(t, sz);
                        }
                    });
                }
            }
        }
        property int nudgeBack: 0
        property string nudgeTheme: ""
        onExited: {
            if (nudgeBack > 0) {
                const sz = nudgeBack, t = nudgeTheme;
                nudgeBack = 0;
                Qt.callLater(() => root.put(t, sz));
                return;
            }
            root.working = "";
            root.refresh();
        }
    }
}
